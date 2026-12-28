module Mtg
  # A player's 1v1 matches against one other player, oldest first. Each match is the
  # player's own MatchDeck.
  Matchup = Struct.new(:opponent, :matches) do
    # The matchups of a player's decks, with the most played first.
    def self.for(decks)
      decks.reject { |deck| deck.event.multiplayer? }.flat_map(&:match_decks)
        .flat_map { |own| own.match.opponents_of(own).map { |opponent| [opponent.player, own] } }
        .group_by(&:first).map { |opponent, pairs| new(opponent, pairs.map(&:last)) }
        .sort_by { |matchup| [-matchup.matches.size, matchup.opponent.name] }
    end

    # Wins, losses and draws, such as "2-1-0".
    def record
      %w[Win Loss Draw].map { |result| matches.count { |match| match.result == result } }.join("-")
    end

    def match_win
      MatchDeck.match_win(matches)
    end

    def game_win
      MatchDeck.game_win(matches)
    end

    def last_match
      matches.last
    end
  end
end
