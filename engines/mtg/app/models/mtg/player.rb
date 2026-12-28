module Mtg
  class Player < ApplicationRecord
    # A first and last name, so that "Pat" can't be saved as someone new.
    FULL_NAME = /\A\S+( \S+)+\z/

    has_many :decks
    has_many :match_decks, through: :decks

    validates :name, format: { with: FULL_NAME, message: "needs a first and last name" }

    # Everyone who has played, by their first draft. The ones who started at the same draft go by how many
    # they have been to, with the most first, then by first name.
    def self.in_order
      drafts = Event.chronological.includes(decks: :player).map { |event| event.decks.map(&:player) }
      attended = drafts.flatten.tally
      drafts.flat_map { |players| players.sort_by { |player| [-attended[player], player.name] } }.uniq
    end

    # The player whose page has this address, such as "pat-smith".
    def self.find_by_address!(address)
      joins(:decks).distinct.find { |player| player.to_param == address } or raise ActiveRecord::RecordNotFound
    end

    # Their name, or their id if it has no letters that an address can have.
    def to_param
      name.parameterize.presence || id.to_s
    end

    def previous
      Player.in_order.take_while { |player| player != self }.last
    end

    def next
      Player.in_order.drop_while { |player| player != self }.second
    end
  end
end
