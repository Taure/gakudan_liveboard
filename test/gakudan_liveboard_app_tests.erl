-module(gakudan_liveboard_app_tests).

-include_lib("eunit/include/eunit.hrl").

prep_stop_outside_shutdown_test() ->
    ?assertEqual(state, gakudan_liveboard_app:prep_stop(state)).
