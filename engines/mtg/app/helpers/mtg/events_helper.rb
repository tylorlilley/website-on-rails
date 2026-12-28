module Mtg
  module EventsHelper
    # Returns these options of the event, with their names
    def option_facts(*options)
      safe_join(options.map { |option| fact(Event::OPTIONS[option], @event.options[option]) })
    end

    # Returns a star for a part of an event's standings that is an estimate for everyone
    def star_for_all(event, part)
      "*" if event.decks.all? { |deck| deck.estimated?(part) }
    end

    # Returns a star for a part of a deck's standing that is an estimate, unless it is one for everyone
    def star_for(deck, part)
      "*" if deck.estimated?(part) && !star_for_all(deck.event, part)
    end

    # Returns everything that an import created. It has to fit in a cookie until the next page shows it
    def import_summary(import)
      events, decks, rounds = import.events, Deck.where(event: import.events).count, Round.where(event: import.events).count
      text = "Created #{events.one? ? "event #{events.first.number}" : "#{events.size} events"} with #{pluralize(decks, "deck")} and #{pluralize(rounds, "round")}."
      { "set" => import.new_sets, "player" => import.new_players }.each do |name, names|
        text += " New #{name.pluralize(names.size)}: #{names.to_sentence}." if names.any?
      end
      text.truncate(1_500)
    end
  end
end
