-module(gakudan_liveboard_app).
-behaviour(application).

-export([start/2, prep_stop/1, stop/1]).

start(_StartType, _StartArgs) ->
    %% Register the {stream, ...} SSE return-handler on Nova's listener; the
    %% live stream is served same-origin, no separate Cowboy (nova#387).
    ok = gakudan_liveboard_sse:register(),
    gakudan_liveboard_sup:start_link().

%% OTP stops gakudan_liveboard before nova, so without this its tree is gone while
%% Nova still accepts requests. Only on node shutdown: `nova:drain/0` leaves the
%% listeners stopped, which would break a suite that stops and restarts
%% gakudan_liveboard.
-spec prep_stop(term()) -> term().
prep_stop(State) ->
    case init:get_status() of
        {stopping, _} -> ok = nova:drain();
        _ -> ok
    end,
    State.

stop(_State) ->
    ok.
