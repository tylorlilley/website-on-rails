class Game < ApplicationRecord
  extend Remembered

  PAGES = "app/views/games/description"

  before_create :set_slug_to_default

  def to_param
    return nil unless persisted?
    slug
  end

  private

  def set_slug_to_default
    self.slug = self.name&.parameterize
  end
end
