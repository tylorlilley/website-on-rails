module Mtg
  # The seasons, sets, event options and dates chosen in a page's filters, and the events that match
  # them. Nothing chosen in a filter means all of it. Without dates, they run from the first draft to today.
  class EventFilter
    TIME_ZONE = ActiveSupport::TimeZone["America/New_York"] # the server's own day changes in the evening here

    attr_reader :from, :to

    def initialize(params)
      @params = params
      @values = Event.includes(:sets, :rounds).to_h do |event| # what each event has for each filter, by its id
        [event.id, { season: event.season.to_s, set: event.set_names.presence, **event.options }]
      end
      @from = date(params[:from]) || Event.minimum(:date)
      @to = date(params[:to]) || TIME_ZONE.today
    end

    def events
      chosen = [:season, :set, *Event::OPTIONS.keys].index_with { |filter| chosen(filter) }.compact_blank
      Event.where(date: from..to, id: @values.select { |_, values| chosen.all? { |filter, wanted| wanted.include?(values[filter]) } }.keys)
    end

    # The values that are ticked in a filter. The address can have a list of them, or just one.
    def chosen(filter)
      Array.wrap(@params[filter]).map(&:to_s).compact_blank.uniq
    end

    # The values there are to tick in a filter, with the text for each.
    def choices(filter)
      return season_choices if filter == :season
      @values.values.filter_map { |values| values[filter] }.uniq.sort.map { |value| [value, value] }
    end

    private

    def season_choices
      Event.seasons.map { |season, *dates| [season.to_s, "#{season} (#{dates.map { |date| date.strftime("%b %Y") }.join(" - ")})"] }
    end

    def date(text)
      Date.iso8601(text.to_s)
    rescue Date::Error
      nil
    end
  end
end
