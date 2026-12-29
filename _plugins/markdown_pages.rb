# frozen_string_literal: true

require "yaml"

# Writes a Markdown copy next to every generated HTML page and exposes its path as page.markdown_url.
# Pages opt out with "markdown: false" in their front matter.
module MarkdownPages
  FENCED_CODE = /(^```.*?^```[^\n]*$)/m
  HTML_COMMENT = /^<!--.*?-->[ \t]*\n?/m

  class << self
    def sources
      @sources ||= {}
    end

    def assign_urls(site)
      (site.posts.docs + site.pages).each do |doc|
        path = doc.destination(site.dest).delete_prefix(site.dest)
        next if !path.end_with?(".html") || doc.data["markdown"] == false

        doc.data["markdown_url"] = path.sub(/\.html\z/, ".md")
      end
    end

    # Rendering replaces the content with HTML, so the Markdown is captured before it.
    def capture(doc, payload)
      site = doc.site
      return unless site.find_converter_instance(Jekyll::Converters::Markdown).matches(doc.extname)

      body = doc.content
      if doc.render_with_liquid?
        # A fresh hash, because Jekyll shares the payload with the HTML render.
        variables = %w(site page jekyll).to_h { |key| [key, payload[key]] }
        variables["markdown_note"] = footer(doc, author: false)
        info = {
          registers: { site: site, page: payload["page"] },
          strict_filters: site.config.dig("liquid", "strict_filters")
        }
        body = doc.renderer.render_liquid(body, variables, info, "#{doc.relative_path}.markdown")
      end
      sources[doc.url] = body
    end

    def write(site)
      docs = (site.posts.docs + site.pages).select { |doc| doc.data["markdown_url"] }
      redirects, docs = docs.partition { |doc| doc.is_a?(JekyllRedirectFrom::RedirectPage) }
      texts = docs.to_h { |doc| [doc.url, document(site, doc)] }

      docs.each { |doc| write_copy(site, doc, texts[doc.url]) }
      # Redirect pages are HTML-only, so the old URL gets the Markdown of its target.
      redirects.each do |page|
        text = texts[page.redirect_to.to_s.delete_prefix(site.config["url"])]
        write_copy(site, page, text) if text
      end
    end

    def clean(site, text)
      text.split(FENCED_CODE).map do |part|
        next part if part.start_with?("```")

        part.gsub(HTML_COMMENT, "")
            .gsub(%r{(\]\(|^\[[^\]]+\]: |(?:src|href)=")/(?!/)}) { "#{Regexp.last_match(1)}#{site.config["url"]}/" }
      end.join
    end

    private

    def write_copy(site, doc, text)
      File.write(site.in_dest_dir(doc.data["markdown_url"]), text)
    end

    def document(site, doc)
      title = doc.data["layout"] == "index" ? site.config["title"] : doc.data["title"]
      meta = { "title" => title, "url" => absolute(site, doc.url) }
      text = body(site, doc)
      if doc.is_a?(Jekyll::Document)
        meta["date"] = doc.date.strftime("%Y-%m-%d")
        meta["tags"] = doc.data["tags"] if doc.data["tags"].any?
        text = join(text, clean(site, footer(doc)))
      end

      "#{meta.to_yaml}---\n\n# #{title}\n\n#{text}\n"
    end

    def footer(doc, author: true)
      lang = Array(doc.data["tags"]).include?("italiano") ? "it" : "en"
      notes = doc.site.config.dig("markdown_notes", lang) || {}
      intro = [(notes["author"] if author), notes["contact"]].compact.join(" ")
      text = join(intro, notes["support"])
      text.empty? ? "" : "---\n\n#{text}"
    end

    def join(*parts)
      parts.map { |part| part.to_s.strip }.reject(&:empty?).join("\n\n")
    end

    def body(site, doc)
      text = join(clean(site, sources[doc.url].to_s), listing(site, doc))
      text.empty? ? "This page is only available as HTML: <#{absolute(site, doc.url)}>" : text
    end

    def listing(site, doc)
      case doc.data["layout"]
      when "index" then index(site, doc)
      when "category" then links(site, site.categories[doc.data["category"] || doc.data["title"]])
      when "tags" then tags(site)
      end
    end

    def index(site, doc)
      pager = doc.pager
      older = "[Older posts](#{absolute(site, pager.next_page_path)}/)" if pager.next_page_path
      intro = "#{site.config["description"]}\n\nIndex of all posts: <#{absolute(site, "/llms.txt")}>"
      join(intro, links(site, pager.posts), older)
    end

    def tags(site)
      site.tags.sort_by { |tag, _| tag.downcase }
          .map { |tag, posts| "## #{tag}\n\n#{links(site, posts)}" }.join("\n\n")
    end

    def links(site, posts)
      Array(posts).map do |post|
        "- [#{post.data["title"]}](#{absolute(site, post.url)}) (#{post.date.strftime("%Y-%m-%d")})"
      end.join("\n")
    end

    def absolute(site, path)
      "#{site.config["url"]}/#{path.to_s.delete_prefix("/")}"
    end
  end
end

module MarkdownFilters
  def markdown_url(doc)
    raise ArgumentError, "no Markdown copy for a page that does not exist" unless doc

    doc["markdown_url"] || raise(ArgumentError, "no Markdown copy for #{doc["url"]}")
  end

  def absolute_markdown_links(text)
    MarkdownPages.clean(@context.registers[:site], text)
  end
end

Liquid::Template.register_filter(MarkdownFilters)
Jekyll::Hooks.register(:site, :pre_render) { |site| MarkdownPages.assign_urls(site) }
Jekyll::Hooks.register(%i[posts pages], :pre_render) { |doc, payload| MarkdownPages.capture(doc, payload) }
Jekyll::Hooks.register(:site, :post_write) { |site| MarkdownPages.write(site) }
