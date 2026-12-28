module Mtg
  # A Magic set, or anything else that was drafted, such as a cube. (Not named Set because
  # Ruby already has one.)
  class CardSet < ApplicationRecord
    self.table_name = "mtg_sets"

    # Shorter names for sets that were drafted together with others, by full name.
    SHORT_NAMES = { "Ravnica: City of Guilds" => "Ravnica" }.freeze

    validates :name, presence: true

    # The full name for a short one, or the same name if it isn't short.
    def self.full_name(name)
      SHORT_NAMES.key(name.titleize) || name
    end

    def short_name
      SHORT_NAMES.fetch(name, name)
    end
  end
end
