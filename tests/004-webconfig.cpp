/******************************************************************************
 * Copyright (C) 2026 Pavel Kalian
 * SPDX-License-Identifier: GPL-3.0-or-later
 ******************************************************************************/

#include "nskwebconfig.h"
#include <catch2/catch_test_macros.hpp>

using namespace NSKPlugin;
using namespace rapidjson;

TEST_CASE("Web configuration page")
{
    NSK nsk;
    nsk.UpdateKnown(known_sentence("GPRMC", true));
    nsk.UpdateKnown(known_sentence("GPGLL", false));

    Document form;
    form.Parse(BuildWebConfigForm(nsk));
    REQUIRE_FALSE(form.HasParseError());
    CHECK(form["values"]["GPRMC"].GetBool());
    CHECK_FALSE(form["values"]["GPGLL"].GetBool());
    CHECK(form["values"]["PGN 127250"].GetBool());
    CHECK(form["fields"].Size() == form["values"].MemberCount());

    const auto count = nsk.Known().size();
    const auto enabled = [&nsk](const char* tag) {
        return nsk.Known().find(known_sentence(tag, false))->enabled;
    };

    // Unknown sentences and wrong types are ignored
    CHECK(ApplyWebConfig(nsk, R"({"GPRMC":false,"GPGLL":"yes","GPXXX":true})"));
    CHECK_FALSE(enabled("GPRMC"));
    CHECK_FALSE(enabled("GPGLL"));
    CHECK(enabled("PGN 127250"));
    CHECK(nsk.Known().size() == count);

    CHECK_FALSE(ApplyWebConfig(nsk, "[]"));
    CHECK_FALSE(ApplyWebConfig(nsk, "{"));
}
