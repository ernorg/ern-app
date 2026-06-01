# frozen_string_literal: true

# Helper for generating meta tags, Open Graph, and Twitter Card metadata.
# Uses the site configuration from config/initializers/site_config.rb.
module MetaHelper
  # Generate Open Graph image URL using the marketing site's API.
  # The marketing site generates dynamic OG images with title and description.
  #
  # @param title [String, nil] The title to display on the OG image
  # @param description [String, nil] The description to display on the OG image
  # @return [String] The full URL to the OG image
  def og_image_url(title: nil, description: nil)
    base_url = site_config[:marketing_url]
    params = {}
    params[:title] = title if title.present?
    params[:description] = description if description.present?

    if params.any?
      "#{base_url}/api/og?#{params.to_query}"
    else
      "#{base_url}/api/og"
    end
  end

  # Generate all meta tags for the current page.
  # Call this in the layout or use content_for(:meta_tags) in controllers.
  #
  # @param title [String] The page title (will be appended with site name)
  # @param description [String] The page description
  # @param canonical [String, nil] The canonical URL (defaults to current page)
  # @param og_title [String, nil] Override for OG title (defaults to title)
  # @param og_description [String, nil] Override for OG description (defaults to description)
  # @param og_image [String, nil] Override for OG image URL
  # @param og_type [String] The OG type (default: "website")
  # @return [ActiveSupport::SafeBuffer] The meta tags HTML
  def meta_tags(
    title:,
    description:,
    canonical: nil,
    og_title: nil,
    og_description: nil,
    og_image: nil,
    og_type: "website"
  )
    current_locale = resolved_locale_for_meta
    canonical_url = canonical || absolute_url_for(localized_path_for(current_path_without_locale, locale: current_locale))
    final_og_title = og_title || title
    final_og_description = og_description || description
    final_og_image = og_image || og_image_url(title: final_og_title, description: final_og_description)
    alternate_links = hreflang_links_for(current_path_without_locale)

    safe_join([
      # Basic meta tags
      tag.meta(name: "description", content: description),
      tag.meta(name: "keywords", content: site_config[:keywords].join(", ")),
      tag.meta(name: "author", content: site_config[:name]),
      tag.link(rel: "canonical", href: canonical_url),
      *alternate_links,

      # Open Graph tags
      tag.meta(property: "og:type", content: og_type),
      tag.meta(property: "og:site_name", content: site_config[:name]),
      tag.meta(property: "og:title", content: final_og_title),
      tag.meta(property: "og:description", content: final_og_description),
      tag.meta(property: "og:url", content: canonical_url),
      tag.meta(property: "og:image", content: final_og_image),
      tag.meta(property: "og:image:width", content: "1200"),
      tag.meta(property: "og:image:height", content: "630"),
      tag.meta(property: "og:locale", content: og_locale_for(current_locale)),

      # Twitter Card tags
      tag.meta(name: "twitter:card", content: "summary_large_image"),
      tag.meta(name: "twitter:site", content: site_config[:twitter]),
      tag.meta(name: "twitter:creator", content: site_config[:twitter]),
      tag.meta(name: "twitter:title", content: final_og_title),
      tag.meta(name: "twitter:description", content: final_og_description),
      tag.meta(name: "twitter:image", content: final_og_image)
    ], "\n    ")
  end

  # Generate default meta tags using site configuration.
  # Used in the layout as a fallback when no page-specific meta is set.
  #
  # @return [ActiveSupport::SafeBuffer] The default meta tags HTML
  def default_meta_tags
    meta_tags(
      title: "#{site_config[:tagline]} – #{site_config[:name]}",
      description: site_config[:description]
    )
  end

  private

  def site_config
    Rails.application.config.site
  end

  def resolved_locale_for_meta
    locale = params[:locale].to_s.strip.downcase
    return Translatable::DEFAULT_LOCALE unless Translatable::SUPPORTED_LOCALE_CODES.include?(locale)

    locale
  end

  def current_path_without_locale
    path = request.path.presence || "/"
    segments = path.split("/").reject(&:blank?)
    first = segments.first
    segments.shift if Translatable::SUPPORTED_LOCALE_CODES.include?(first)

    rebuilt = "/#{segments.join("/")}"
    rebuilt == "/" ? "/" : rebuilt.chomp("/")
  end

  def localized_path_for(path, locale:)
    normalized_path = path.presence || "/"
    normalized_path = "/#{normalized_path}" unless normalized_path.start_with?("/")
    return normalized_path if locale == Translatable::DEFAULT_LOCALE
    return normalized_path unless Translatable::NON_DEFAULT_LOCALE_CODES.include?(locale)

    normalized_path == "/" ? "/#{locale}" : "/#{locale}#{normalized_path}"
  end

  def absolute_url_for(path)
    "#{site_config[:url].to_s.chomp('/')}#{path}"
  end

  def hreflang_links_for(path_without_locale)
    tags = Translatable::SUPPORTED_LOCALE_CODES.map do |locale|
      tag.link(
        rel: "alternate",
        hreflang: locale,
        href: absolute_url_for(localized_path_for(path_without_locale, locale:))
      )
    end

    tags << tag.link(
      rel: "alternate",
      hreflang: "x-default",
      href: absolute_url_for(localized_path_for(path_without_locale, locale: Translatable::DEFAULT_LOCALE))
    )

    tags
  end

  def og_locale_for(locale)
    {
      "en" => "en_US",
      "es" => "es_ES",
      "pt-pt" => "pt_PT",
      "pt-br" => "pt_BR",
      "fr" => "fr_FR",
      "de" => "de_DE",
      "it" => "it_IT",
      "ja" => "ja_JP",
      "ko" => "ko_KR",
      "zh" => "zh_CN",
      "ar" => "ar_AR"
    }.fetch(locale, "en_US")
  end
end
