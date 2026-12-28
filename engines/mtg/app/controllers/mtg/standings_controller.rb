module Mtg
  # Standings over every saved event, or over the ones that match the filters.
  class StandingsController < ApplicationController
    def index
      @filter = EventFilter.new(params)
      @events = @filter.events.chronological.load
      @totals = Deck.totals(@events)
    end
  end
end
