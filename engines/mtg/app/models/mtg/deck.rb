module Mtg
  # The deck a player drafted in an event, where it finished and the points it earned. Old
  # decks can have a name, their colors, both or neither.
  class Deck < ApplicationRecord
    COLORS = %w[W U B R G].freeze

    belongs_to :event
    belongs_to :player
    has_many :match_decks

    # With how many games it played, as `games`. Like in an event's standings, a bye has 2.
    scope :with_games, -> { select("mtg_decks.*, (SELECT SUM(games_won + games_lost + games_tied) FROM mtg_match_decks WHERE deck_id = mtg_decks.id) AS games") }

    # What each player's decks in the given events add up to, ranked by league points, then match points,
    # then game points. Players tied on all three share a rank, and the one who played in the latest of
    # these events is listed first.
    def self.totals(events)
      decks = joins(:event).merge(events.chronological).preload(:event, :player)
      order = decks.map(&:event).uniq
      totals = decks.group_by(&:player).map { |player, own| Total.new(player, own) }
        .sort_by { |total| [*total.score.map(&:-@), -order.index(total.last_event), total.player.name] }
      totals.each { |total| total.rank = totals.index { |other| other.score == total.score } + 1 }
    end

    # The color in the most of these decks, such as "U", or every color that is tied for it, such
    # as "WU". Only the letters before the first space are colors. There is none without any.
    def self.most_played_colors(decks)
      counts = decks.flat_map { |deck| deck.colors.to_s.split(" ").first.to_s.chars & COLORS }.tally
      COLORS.select { |color| counts[color] && counts[color] == counts.values.max }.join.presence
    end

    # Whether a part of its standing had to be estimated, because the draft's records are
    # missing: "Place", "Record", "OMW%", "GW%", "OGW%" or "GP".
    def estimated?(part)
      estimated.to_s.split(", ").include?(part)
    end

    # Wins, losses and draws, such as "2-1-0".
    def record
      [wins, losses, draws].join("-")
    end

    # The players that this deck's player faced.
    def opponents
      match_decks.flat_map { |match_deck| match_deck.match.opponents_of(match_deck) }.map(&:player)
    end

    def description
      [colors, name].compact_blank.join(" ")
    end
  end
end
