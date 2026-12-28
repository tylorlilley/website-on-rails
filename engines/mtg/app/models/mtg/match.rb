module Mtg
  class Match < ApplicationRecord
    belongs_to :round
    has_many :match_decks, -> { order(:id) }, inverse_of: :match

    def bye?
      match_decks.first.bye?
    end

    # Who a deck faced, which is everyone else in a multiplayer match. Two players once shared the second seat
    # of a 1v1 match, so there can be two of them, and those two didn't face each other. A bye has none.
    def opponents_of(match_deck)
      return match_decks - [match_deck] if round.event.multiplayer?
      first, *others = match_decks
      match_deck == first ? others : [first]
    end

    # Who won a 1v1 match, such as "Pat Smith wins", or "Draw".
    def result
      first, *others = match_decks
      return "Draw" if first.result == "Draw"
      "#{(first.result == "Loss" ? others : [first]).map { |winner| winner.player.name }.join(" & ")} wins"
    end
  end
end
