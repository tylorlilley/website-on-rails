require_relative 'boot'

require 'rails/all'

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

require_relative "../engines/mtg/lib/mtg/engine"

module SampleApp
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 6.0

    # The site has no uploaded images to resize. Without this Rails warns that the gem for it is missing.
    config.active_storage.variant_processor = :disabled
    config.eager_load_paths += %W(#{config.root}/lib)
  end
end
