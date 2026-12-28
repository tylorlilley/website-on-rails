module Mtg
  # A deck's record in a match. The result is "Win", "Loss", "Draw" or "Bye".
  class MatchDeck < ApplicationRecord
    RESULTS = %w[Win Loss Draw Bye].freeze

    belongs_to :match
    belongs_to :deck
    has_one :player, through: :deck

    # The percentage of these matches that were won, and of the games in them. A draw counts as a
    # third of a win, like in an event's standings. There is none without any matches.
    def self.match_win(matches)
      results = matches.map(&:result).tally
      percent(results.fetch("Win", 0), results.fetch("Draw", 0), matches.size)
    end

    def self.game_win(matches)
      won, lost, tied = %i[games_won games_lost games_tied].map { |games| matches.sum(&games) }
      percent(won, tied, won + lost + tied)
    end

    def self.percent(won, tied, played)
      (100.0 * (3 * won + tied) / (3 * played)).round(1) if played > 0
    end
    private_class_method :percent

    def event
      match.round.event
    end

    def bye?
      result == "Bye"
    end

    # Whether its player left the event after this match.
    def dropped?
      deck.dropped? && event.last_rounds[deck_id] == match.round.number
    end

    # Whether its opponent is an estimate.
    def estimated_opponent?
      match.round.estimated == "matches"
    end

    # Whether its opponent or score is an estimate.
    def estimated?
      match.round.estimated.present?
    end

    # Games won and lost, then tied if there were any, such as "2-1" or "1-1-1".
    def score
      [games_won, games_lost, *(games_tied if games_tied > 0)].join("-")
    end
  end
end
