# Everything for the Magic draft league: the draft tool, the saved drafts and the standings.
# It is loaded by one line in config/application.rb.
module Mtg
  # Every table name starts with this.
  def self.table_name_prefix
    "mtg_"
  end

  # Needed to run, save and import drafts. Nobody can unless this is set on the server.
  def self.admin_password
    ENV["MTG_DRAFT_ADMIN"].presence
  end

  # Needed to see any of the draft pages. Without it, only the admin can.
  def self.viewer_password
    ENV["MTG_DRAFT_VIEWER"].presence
  end

  class Engine < Rails::Engine
    # Runs this folder's migrations with the site's own, and prepares its stylesheet for production.
    initializer "mtg" do |app|
      app.config.paths["db/migrate"].concat(paths["db/migrate"].expanded)
      app.config.assets.precompile << "mtg.css"
    end
  end
end
