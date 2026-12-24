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
#include "node/RenderNodeContext.h"

namespace skiko {
namespace node {

RenderNodeContext::RenderNodeContext(bool measureDrawBounds, bool snapshotCache)
    : measureDrawBounds(measureDrawBounds), snapshotCache(snapshotCache) {
}

void RenderNodeContext::setLightingInfo(
    const LightGeometry& lightGeometry,
    const LightInfo& lightInfo
) {
    this->lightGeometry = lightGeometry;
    this->lightInfo = lightInfo;
}

} // namespace node
} // namespace skiko
