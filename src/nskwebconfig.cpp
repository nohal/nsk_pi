/******************************************************************************
 * Copyright (C) 2026 Pavel Kalian
 * SPDX-License-Identifier: GPL-3.0-or-later
 ******************************************************************************/

#include "nskwebconfig.h"

#include "rapidjson/stringbuffer.h"
#include "rapidjson/writer.h"

#include <wx/intl.h>
#include <wx/string.h>

PLUGIN_BEGIN_NAMESPACE

using namespace rapidjson;

std::string BuildWebConfigForm(NSK& nsk)
{
    Document d(kObjectType);
    auto& allocator = d.GetAllocator();
    Value fields(kArrayType);
    Value values(kObjectType);
    const auto add = [&](const std::string& key, const wxString& label,
                         const char* type, Value value) {
        Value field(kObjectType);
        field.AddMember("key", key, allocator);
        field.AddMember("label", std::string(label.ToUTF8().data()), allocator);
        field.AddMember("type", StringRef(type), allocator);
        fields.PushBack(field, allocator);
        values.AddMember(Value(key, allocator), value, allocator);
    };
    const auto info
        = [&](const char* key, const wxString& label, const std::string& text) {
              add(key, label, "info", Value(text, allocator));
          };
    const auto number = [](size_t n) { return std::to_string(n); };

    // The tags of the sentences are in upper case, the keys can't collide
    info("n0183_rate", _("NMEA 0183 sentences/s"), number(nsk.NMEARate()));
    info("n2k_rate", _("NMEA 2000 messages/s"), number(nsk.N2KRate()));
    info("sk_rate", _("Signal K deltas/s"), number(nsk.SKRate()));
    info("n0183_total", _("NMEA 0183 total"), number(nsk.NMEATotal()));
    info("n0183_errors", _("NMEA 0183 errors"), number(nsk.TotalNMEAErrors()));
    info("n2k_total", _("NMEA 2000 total"), number(nsk.N2KTotal()));
    info("n2k_ignored", _("NMEA 2000 ignored"), number(nsk.TotalN2KIgnored()));
    info("n2k_errors", _("NMEA 2000 errors"), number(nsk.TotalN2KErrors()));
    info("sk_total", _("Signal K deltas total"), number(nsk.SKTotal()));
    info("unimplemented_total", _("Unimplemented sentences total"),
        number(nsk.TotalUnimplemented()));
    info("unimplemented", _("Unimplemented sentences"), nsk.Unimplemented());
    for (const auto& known : nsk.Known()) {
        add(known.talker_tag,
            wxString::Format(
                _("Convert %s"), wxString::FromUTF8(known.talker_tag.c_str())),
            "bool", Value(known.enabled));
    }

    d.AddMember("title", "NSK", allocator);
    d.AddMember("fields", fields, allocator);
    d.AddMember("values", values, allocator);
    StringBuffer buf;
    Writer<StringBuffer> writer(buf);
    d.Accept(writer);
    return buf.GetString();
}

bool ApplyWebConfig(NSK& nsk, const std::string& values)
{
    Document d;
    d.Parse(values);
    if (d.HasParseError() || !d.IsObject()) {
        return false;
    }
    // A copy, UpdateKnown() changes the set
    const auto known = nsk.Known();
    for (const auto& sentence : known) {
        const auto it = d.FindMember(sentence.talker_tag);
        if (it != d.MemberEnd() && it->value.IsBool()) {
            nsk.UpdateKnown(
                known_sentence(sentence.talker_tag, it->value.GetBool()));
        }
    }
    return true;
}

PLUGIN_END_NAMESPACE
