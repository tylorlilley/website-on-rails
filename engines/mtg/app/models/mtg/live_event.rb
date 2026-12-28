module Mtg
  # The event being played right now, which the draft tool changes and everyone else can watch. There
  # is never more than one. After it is saved to the standings it stays here until the next one starts,
  # so that the pages still showing it can move on to the saved event.
  class LiveEvent < ApplicationRecord
    MOST_CHARACTERS = 200_000 # in `state`, which is many times what 8 players need
    LOCK = Mutex.new

    self.locking_column = :version # goes up with each change, and refuses one that is based on an older version

    belongs_to :event, optional: true # the saved one

    before_update :set_round_starts
    after_commit { LiveEvent.forget_latest }

    # The one being played, if there is one.
    def self.current
      find_by(event_id: nil)
    end

    # Whether a page showing this version is up to date. Both are nil when it shows that nothing is being
    # played. Open pages ask this every 5 seconds, so the latest version is kept in the server's memory:
    # a database that is paid for by the hour can then sleep until something changes or a page is opened.
    # This needs the site to run as one process, as it does with Puma's threads.
    def self.latest?(id, version)
      LOCK.synchronize do
        @latest = where(event_id: nil).pick(:id, :version) || [nil, nil] unless @latest == [id, version]
        @latest == [id, version]
      end
    end

    # After every change. The lock keeps an answer read just before the change from being remembered after it.
    def self.forget_latest
      LOCK.synchronize { @latest = nil }
    end

    # Whether this is an event from the draft tool, as JSON.
    def self.right_state?(text)
      return false if text.to_s.size > MOST_CHARACTERS
      event = JSON.parse(text.to_s)
      event.is_a?(Hash) && event["players"].is_a?(Array) && event["players"].all?(Hash)
    rescue JSON::ParserError
      false
    end

    # Nothing if one is already being played, or if its number is taken.
    def self.start(state)
      season, group, game = JSON.parse(state).values_at("season", "group", "game")
      return if Event.exists?(season: season, group: group || 0, game: game)

      transaction do
        where.not(event_id: nil).delete_all
        create!(state: state, timer_set_at: Time.current)
      end
    rescue ActiveRecord::RecordNotUnique
      nil
    end

    # The names of the last event's players if it was saved in the past day, to start another one with.
    def self.recent_names
      last = where.not(event_id: nil).find_by(updated_at: 1.day.ago..)
      last ? last.details["players"].pluck("name") : []
    end

    # Saves the admin's changes to the event's `state`, its `timer` or both. It doesn't when `version` is no
    # longer the latest one, because then they were made on a page that was missing someone's changes.
    def change(version, state: nil, timer: nil)
      self.version = version
      self.state = state if state
      assign_attributes(timer_running: timer[:running], timer_elapsed: timer[:elapsed], timer_set_at: Time.current) if timer
      save!
    rescue ActiveRecord::StaleObjectError
      false
    end

    # Ends it, now that it is saved as `event`. Only this knows when everything started.
    def finish(event)
      event.update!(started_at: created_at, finished_at: Time.current)
      event.rounds.each { |round| round.update!(started_at: round_starts[round.number.to_s] || (created_at if round.number == 1)) }
      update!(event: event)
    end

    def details
      JSON.parse(state)
    end

    # Everything a page needs to show it. Only the admin sees where everyone is right now, and the colors that
    # others are playing. The timer is sent as how long it has run, so that it is right on devices whose clocks are wrong.
    def for_page(admin:)
      shown = details
      unless admin
        shown.delete("location")
        shown["players"].each { |player| player.delete("colors") }
      end
      { id: id, version: version, state: shown, timer: { running: timer_running, elapsed: elapsed } }
    end

    # How many milliseconds the round's timer has run.
    def elapsed
      timer_elapsed + (timer_running ? ((Time.current - timer_set_at) * 1000).round : 0)
    end

    private

    # A round starts when its pairings are made, and then again when its timer starts from the beginning.
    # Going back to an earlier round forgets the later ones.
    def set_round_starts
      before, last = [state_was, state].map { |event| JSON.parse(event)["roundsData"].to_a.size }
      timed = timer_running && !timer_running_was && timer_elapsed_was <= 0
      round_starts.delete_if { |number, _| number.to_i > last }
      round_starts[last.to_s] = Time.current.iso8601(3) if last > before || timed
    end
  end
end
