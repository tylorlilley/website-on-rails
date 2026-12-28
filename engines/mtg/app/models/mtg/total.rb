module Mtg
  # What one player's decks add up to, with the oldest deck first. See Deck.totals.
  Total = Struct.new(:player, :decks, :rank) do
    %i[league_points match_points game_points].each do |points|
      define_method(points) { decks.sum(&points) }
    end

    def score
      [league_points, match_points, game_points]
    end

    # Wins, losses and draws, such as "2-1-0". A bye is a win, like in an event's standings.
    def record
      %i[wins losses draws].map { |results| decks.sum(&results) }.join("-")
    end

    # The percentage of the match points or game points it could have. Like in an event's standings, a bye is a
    # 2-0 win and the least is 33%. `game_win` is only for decks that were loaded with_games.
    def match_win
      percent(match_points, decks.sum { |deck| deck.wins + deck.losses + deck.draws })
    end

    def game_win
      percent(game_points, decks.sum { |deck| deck.games.to_i })
    end

    def drafts
      decks.size
    end

    # How many events it finished in one of the first `places`.
    def finishes(places)
      decks.count { |deck| deck.place <= places }
    end

    # The average number of league points earned at each draft attended.
    def points_per_draft
      league_points.fdiv(drafts)
    end

    def byes
      decks.count(&:bye?)
    end

    def drops
      decks.count(&:dropped?)
    end

    def first_event
      decks.first.event
    end

    def last_event
      decks.last.event
    end

    private

    def percent(points, played)
      played > 0 ? [100.0 * points / (3 * played), 33].max : 33
    end
  end
end
