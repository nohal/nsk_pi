/******************************************************************************
 * Copyright (C) 2026 Pavel Kalian
 * SPDX-License-Identifier: GPL-3.0-or-later
 ******************************************************************************/

#ifndef _NSKWEBCONFIG_H_
#define _NSKWEBCONFIG_H_

#include "nsk.h"
#include "pi_common.h"

#include <string>

PLUGIN_BEGIN_NAMESPACE

/// Describe the statistics and settings for the touch friendly configuration
/// page, see opencpn-libs/webconfig/README.md
///
/// \param nsk The converter
/// \return JSON text with the form
std::string BuildWebConfigForm(NSK& nsk);

/// Apply the values edited on the page. Only sentences already known are
/// updated, anything else is ignored.
///
/// \param nsk The converter
/// \param values JSON text with the values
/// \return false if the values are not a JSON object
bool ApplyWebConfig(NSK& nsk, const std::string& values);

PLUGIN_END_NAMESPACE

#endif //_NSKWEBCONFIG_H_
