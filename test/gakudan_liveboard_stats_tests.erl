-module(gakudan_liveboard_stats_tests).
-include_lib("eunit/include/eunit.hrl").

-define(RUN, ~"run-1").

stats_test_() ->
    {foreach, fun start/0, fun stop/1, [
        {"an unknown run reads as empty", fun unknown/0},
        {"a subscriber gets the updated stats", fun subscribe/0},
        {"an index subscriber hears lifecycle events only", fun index/0},
        {"a dead subscriber is dropped", fun dead/0}
    ]}.

start() ->
    {ok, _} = application:ensure_all_started(telemetry),
    {ok, Pid} = gakudan_liveboard_stats:start_link(),
    true = unlink(Pid),
    Pid.

stop(Pid) ->
    Ref = monitor(process, Pid),
    exit(Pid, shutdown),
    receive
        {'DOWN', Ref, process, Pid, _} -> ok
    end.

unknown() ->
    ?assertMatch(
        #{status := unknown, turns := 0, events := []}, gakudan_liveboard_stats:get(~"nope")
    ).

subscribe() ->
    ok = gakudan_liveboard_stats:subscribe(?RUN),
    telemetry:execute(
        [gakudan, llm, request, stop], #{tokens_in => 3, tokens_out => 5}, #{run_id => ?RUN}
    ),
    Stats = receive_stats(),
    ?assertMatch(#{tokens_in := 3, tokens_out := 5, llm_calls := 1}, Stats),
    ?assertEqual(Stats, gakudan_liveboard_stats:get(?RUN)).

index() ->
    ok = gakudan_liveboard_stats:subscribe_index(),
    telemetry:execute([gakudan, turn, stop], #{}, #{run_id => ?RUN}),
    telemetry:execute([gakudan, run, start], #{}, #{run_id => ?RUN}),
    receive
        {gakudan_liveboard_index, RunId} -> ?assertEqual(?RUN, RunId)
    after 1000 -> error(no_index_message)
    end,
    ?assertMatch(#{status := running, turns := 1}, gakudan_liveboard_stats:get(?RUN)).

dead() ->
    Self = self(),
    {Sub, Ref} = spawn_monitor(fun() ->
        ok = gakudan_liveboard_stats:subscribe(?RUN),
        Self ! subscribed
    end),
    receive
        {'DOWN', Ref, process, Sub, _} -> ok
    end,
    ?assertEqual(subscribed, receive_any()),
    ok = gakudan_liveboard_stats:subscribe(?RUN),
    telemetry:execute([gakudan, run, cancelled], #{}, #{run_id => ?RUN}),
    ?assertMatch(#{status := cancelled}, receive_stats()),
    #{subs := #{?RUN := Pids}} = sys:get_state(gakudan_liveboard_stats),
    ?assertEqual([self()], Pids).

receive_stats() ->
    receive
        {gakudan_liveboard_stats, ?RUN, Stats} -> Stats
    after 1000 -> error(no_stats_message)
    end.

receive_any() ->
    receive
        Msg -> Msg
    after 1000 -> error(no_message)
    end.
