# frozen_string_literal: true

require "yaml"

# Writes an index.md next to every generated index.html.
module MarkdownPages
  DONATIONS = /^\{%-? *include donations\.html *-?%\}\n?/
  FENCED_CODE = /(^```.*?^```[^\n]*$)/m
  HTML_COMMENT = /^<!--.*?-->[ \t]*\n?/m

  class << self
    def sources
      @sources ||= {}
    end

    # Rendering replaces the content with HTML, so the Markdown is captured before it.
    def capture(doc, payload)
      return unless [".md", ".markdown"].include?(doc.extname)

      body = doc.content.gsub(DONATIONS, "")
      if doc.render_with_liquid?
        info = { registers: { site: doc.site, page: payload["page"] } }
        body = doc.site.liquid_renderer.file("#{doc.relative_path}.markdown").parse(body).render!(payload, info)
      end
      sources[doc.url] = body
    end

    def write(site)
      docs = (site.posts.docs + site.pages).select { |doc| doc.destination(site.dest).end_with?("/index.html") }
      redirects, docs = docs.partition { |doc| doc.is_a?(JekyllRedirectFrom::RedirectPage) }
      output = docs.to_h { |doc| [doc.url, document(site, doc)] }

      # Redirect pages are HTML-only, so the old URL gets the Markdown of its target.
      redirects.each do |page|
        target = page.data.dig("redirect", "to").to_s.delete_prefix(site.config["url"])
        output[page.url] = output[target] if output.key?(target)
      end

      output.each do |url, text|
        path = site.in_dest_dir(url, "index.md")
        File.write(path, text)
      end
    end

    private

    def document(site, doc)
      title = doc.data["layout"] == "index" ? site.config["title"] : doc.data["title"]
      meta = { "title" => title, "url" => absolute(site, doc.url) }
      if doc.is_a?(Jekyll::Document)
        meta["date"] = doc.date.strftime("%Y-%m-%d")
        meta["tags"] = doc.data["tags"] if doc.data["tags"].any?
      end

      "#{meta.to_yaml}---\n\n# #{title}\n\n#{body(site, doc).strip}\n"
    end

    def body(site, doc)
      case doc.data["layout"]
      when "index" then index(site, doc)
      when "category" then links(site, site.categories[doc.data["category"] || doc.data["title"]])
      when "tags" then tags(site)
      else
        source = sources[doc.url]
        return "This page is only available as HTML: <#{absolute(site, doc.url)}>" unless source

        clean(site, source)
      end
    end

    def index(site, doc)
      pager = doc.pager
      older = "[Older posts](#{absolute(site, pager.next_page_path)}/)" if pager.next_page_path
      intro = "#{site.config["description"]}\n\nIndex of all posts: <#{absolute(site, "/llms.txt")}>"
      [intro, links(site, pager.posts), older].compact.join("\n\n")
    end

    def tags(site)
      site.tags.sort_by { |tag, _| tag.downcase }
          .map { |tag, posts| "## #{tag}\n\n#{links(site, posts)}" }.join("\n\n")
    end

    def links(site, posts)
      Array(posts).sort.reverse.map do |post|
        "- [#{post.data["title"]}](#{absolute(site, post.url)}) (#{post.date.strftime("%Y-%m-%d")})"
      end.join("\n")
    end

    def clean(site, text)
      text.split(FENCED_CODE).map do |part|
        next part if part.start_with?("```")

        part.gsub(HTML_COMMENT, "")
            .gsub(%r{(\]\(|^\[[^\]]+\]: |(?:src|href)=")/(?!/)}) { "#{Regexp.last_match(1)}#{site.config["url"]}/" }
      end.join
    end

    def absolute(site, path)
      "#{site.config["url"]}/#{path.to_s.delete_prefix("/")}"
    end
  end
end

Jekyll::Hooks.register(%i[posts pages], :pre_render) { |doc, payload| MarkdownPages.capture(doc, payload) }
Jekyll::Hooks.register(:site, :post_write) { |site| MarkdownPages.write(site) }
