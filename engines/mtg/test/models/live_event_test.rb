require_relative '../test_helper'

module Mtg
  class LiveEventTest < ActiveSupport::TestCase
    STATE = { players: [{ name: "Pat Smith", colors: "UR" }, { name: "Sam Jones", colors: "" }], location: "12 Main St", rounds: 3 }.to_json
    CHANGED = STATE.sub("3", "4").freeze

    test "there is only ever one being played" do
      live = LiveEvent.start(STATE)
      assert_equal live, LiveEvent.current
      assert_nil LiveEvent.start(STATE)
      assert_equal [live.id], LiveEvent.ids
      assert_raises(ActiveRecord::RecordNotUnique) { LiveEvent.create!(state: STATE, timer_set_at: Time.current) }
    end

    test "one that was saved is over, and makes room for the next" do
      live = LiveEvent.start(STATE)
      live.update!(event: saved_event)
      assert_nil LiveEvent.current
      assert_equal ["Pat Smith", "Sam Jones"], LiveEvent.recent_names
      travel(25.hours) { assert_equal [], LiveEvent.recent_names }
      following = LiveEvent.start(STATE)
      assert_not_equal live.id, following.id
      assert_equal [following.id], LiveEvent.ids
      assert_equal [], LiveEvent.recent_names
    end

    test "deleting the saved event doesn't bring it back" do
      LiveEvent.start(STATE).update!(event: saved_event)
      Event.delete_all
      assert_nil LiveEvent.current
    end

    test "a change needs the latest version" do
      live = LiveEvent.start(STATE)
      assert live.change(1, state: CHANGED)
      assert_not live.change(1, state: STATE, timer: { running: true, elapsed: 5 })
      live.reload
      assert_equal [2, CHANGED, false], [live.version, live.state, live.timer_running]
    end

    test "the timer goes on by the server's clock while it is running" do
      freeze_time
      live = LiveEvent.start(STATE)
      assert_equal 0, live.elapsed
      live.change(1, timer: { running: true, elapsed: 60_000 })
      travel 90.seconds
      assert_equal 150_000, live.reload.elapsed
      live.change(2, state: CHANGED) # which leaves the timer alone
      assert_equal [150_000, true, 90.seconds.ago], [live.reload.elapsed, live.timer_running, live.timer_set_at]
      live.change(3, timer: { running: false, elapsed: 150_000 })
      travel 90.seconds
      assert_equal 150_000, live.reload.elapsed
    end

    test "a saved event gets when it and its rounds started and finished" do
      freeze_time
      began = Time.current
      state = ->(rounds) { { players: [], roundsData: [{}] * rounds }.to_json }
      live, version = LiveEvent.start(state.call(1)), 0
      after = lambda do |minutes, **changes|
        travel minutes.minutes
        assert live.reload.change(version += 1, **changes)
      end
      running, paused = { running: true, elapsed: 0 }, { running: false, elapsed: 0 }
      after.call(40, timer: running) # when the draft is over
      after.call(10, timer: paused.merge(elapsed: 600_000))
      after.call(1, timer: running.merge(elapsed: 600_000)) # going on isn't a new start
      after.call(9, state: state.call(2), timer: paused) # at 60 minutes, and its timer is never used
      after.call(20, state: state.call(3), timer: paused)
      after.call(5, state: state.call(2), timer: paused) # reopened
      after.call(5, state: state.call(3), timer: paused) # at 90 minutes
      event = saved_event(rounds: 3)
      travel 30.minutes
      live.reload.finish(event)
      assert_equal [0, 120, 40, 60, 90], [event.started_at, event.finished_at, *event.reload.rounds.map(&:started_at)].map { |time| ((time - began) / 60).round }
      assert_nil LiveEvent.current
    end

    test "an event that never used its timer started round 1 when it started" do
      event = saved_event(rounds: 1)
      live = LiveEvent.start(STATE)
      live.finish(event)
      assert_equal live.created_at, event.rounds.first.started_at
    end

    test "only the admin gets the location and everyone's colors" do
      live = LiveEvent.start(STATE)
      assert_equal JSON.parse(STATE), live.for_page(admin: true)[:state]
      assert_equal({ "players" => [{ "name" => "Pat Smith" }, { "name" => "Sam Jones" }], "rounds" => 3 }, live.for_page(admin: false)[:state])
    end

    private

    def saved_event(rounds: 0)
      Event.create!(number: "6.0.1", date: "2026-12-31").tap do |event|
        rounds.times { |i| event.rounds.create!(number: i + 1) }
      end
    end
  end
end
