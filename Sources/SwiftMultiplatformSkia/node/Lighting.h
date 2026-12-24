/*
 * Copyright JetBrains s.r.o. and respective authors and developers.
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *      http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */
// Modified for SwiftMultiplatform: taken from Skiko (skiko/src/commonMain/cpp/common), only the includes differ.
#pragma once
#include "include/core/SkPoint3.h"

// Adoption of frameworks/base/libs/hwui/Lighting.h

namespace skiko {
namespace node {

struct LightGeometry {
    SkPoint3 center;
    float radius;
};

struct LightInfo {
    float ambientShadowAlpha;
    float spotShadowAlpha;
};

} // namespace node
} // namespace skiko
