module Mtg
  # Everything one player has done, over every saved event or over the ones that match the filters.
  class PlayersController < ApplicationController
    def show
      @player = Player.find_by_address!(params[:name])
      @filter = EventFilter.new(params)
      @events = @filter.events.chronological.load
      @totals = Deck.with_games.totals(@events)
      @total = @totals.find { |total| total.player == @player } # none if they weren't in these events
      @decks = @player.decks.joins(:event).merge(@events).preload(event: :sets, match_decks: { match: [{ round: :event }, { match_decks: :player }] })
      faced = @decks.flat_map(&:opponents)
      @opponents = @totals.select { |total| faced.include?(total.player) } # each one once, however often they met
      @matchups = Matchup.for(@decks)
      @estimates = Event.estimates_in(@events)
    end
  end
end
