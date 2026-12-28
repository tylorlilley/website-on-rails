module Mtg
  # A set used in an event. An event can use several, such as Ravnica + Guildpact.
  class EventSet < ApplicationRecord
    belongs_to :event
    belongs_to :set, class_name: "Mtg::CardSet"
  end
end
