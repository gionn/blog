# frozen_string_literal: true

require "yaml"

# Writes a Markdown copy next to every generated HTML page and exposes its path as page.markdown_url.
module MarkdownPages
  EXCLUDED = ["/404.html"].freeze
  DONATIONS = /^\{%-? *include donations\.html *-?%\}\n?/
  # Keep the support links in sync with _includes/donations.html.
  NOTES = {
    en: {
      author: "Written by [Giovanni Toraldo](/about/), DevOps engineer and backend developer based in Lucca, Italy.",
      contact: "If you need consultancy or support with software development, especially DevOps, automation " \
               "and backend work, [get in touch](/contact/). Pro bono work for non-profits and " \
               "work-for-equity arrangements with startups are welcome too.",
      support: "If this content helped you solve a real-world or business problem, the author would love your " \
               "support: [PayPal](https://paypal.me/gionn) or [Buy me a coffee](https://buymeacoffee.com/gionn)."
    },
    it: {
      author: "Scritto da [Giovanni Toraldo](/about/), DevOps engineer e sviluppatore backend di Lucca.",
      contact: "Se hai bisogno di consulenza o supporto nello sviluppo software, in particolare su DevOps, " \
               "automazione e backend, [contattami](/contact/). Valuto anche collaborazioni pro bono per " \
               "organizzazioni non profit o work for equity con startup.",
      support: "Se questo contenuto ti ha aiutato a risolvere un problema concreto, personale o di lavoro, " \
               "l'autore apprezzerebbe molto il tuo supporto: [PayPal](https://paypal.me/gionn) o " \
               "[Buy me a coffee](https://buymeacoffee.com/gionn)."
    }
  }.freeze
  FENCED_CODE = /(^```.*?^```[^\n]*$)/m
  HTML_COMMENT = /^<!--.*?-->[ \t]*\n?/m

  class << self
    def sources
      @sources ||= {}
    end

    def assign_urls(site)
      (site.posts.docs + site.pages).each do |doc|
        path = doc.destination(site.dest).delete_prefix(site.dest)
        next if !path.end_with?(".html") || EXCLUDED.include?(path)

        doc.data["markdown_url"] = path.sub(/\.html\z/, ".md")
      end
    end

    # Rendering replaces the content with HTML, so the Markdown is captured before it.
    def capture(doc, payload)
      return unless [".md", ".markdown"].include?(doc.extname)

      body = doc.content.gsub(DONATIONS, "---\n\n#{NOTES[:en].values_at(:contact, :support).join("\n\n")}\n")
      if doc.render_with_liquid?
        info = { registers: { site: doc.site, page: payload["page"] } }
        body = doc.site.liquid_renderer.file("#{doc.relative_path}.markdown").parse(body).render!(payload, info)
      end
      sources[doc.url] = body
    end

    def write(site)
      docs = (site.posts.docs + site.pages).select { |doc| doc.data["markdown_url"] }
      redirects, docs = docs.partition { |doc| doc.is_a?(JekyllRedirectFrom::RedirectPage) }
      by_url = docs.to_h { |doc| [doc.url, document(site, doc)] }
      output = docs.to_h { |doc| [doc.data["markdown_url"], by_url[doc.url]] }

      # Redirect pages are HTML-only, so the old URL gets the Markdown of its target.
      redirects.each do |page|
        target = page.data.dig("redirect", "to").to_s.delete_prefix(site.config["url"])
        output[page.data["markdown_url"]] = by_url[target] if by_url.key?(target)
      end

      output.each { |path, text| File.write(site.in_dest_dir(path), text) }
    end

    private

    def document(site, doc)
      title = doc.data["layout"] == "index" ? site.config["title"] : doc.data["title"]
      meta = { "title" => title, "url" => absolute(site, doc.url) }
      if doc.is_a?(Jekyll::Document)
        meta["date"] = doc.date.strftime("%Y-%m-%d")
        meta["tags"] = doc.data["tags"] if doc.data["tags"].any?
      end

      text = body(site, doc).strip
      text += "\n\n---\n\n#{clean(site, footer(doc))}" if doc.is_a?(Jekyll::Document)

      "#{meta.to_yaml}---\n\n# #{title}\n\n#{text}\n"
    end

    def footer(doc)
      note = NOTES[doc.data["tags"].include?("italiano") ? :it : :en]
      "#{note[:author]} #{note[:contact]}\n\n#{note[:support]}"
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

module MarkdownUrlFilter
  def markdown_url(doc)
    doc["markdown_url"] || raise(ArgumentError, "no Markdown copy for #{doc["url"]}")
  end
end

Liquid::Template.register_filter(MarkdownUrlFilter)
Jekyll::Hooks.register(:site, :pre_render) { |site| MarkdownPages.assign_urls(site) }
Jekyll::Hooks.register(%i[posts pages], :pre_render) { |doc, payload| MarkdownPages.capture(doc, payload) }
Jekyll::Hooks.register(:site, :post_write) { |site| MarkdownPages.write(site) }
