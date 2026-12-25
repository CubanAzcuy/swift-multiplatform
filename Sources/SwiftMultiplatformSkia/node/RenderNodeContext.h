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
#include "include/core/SkRefCnt.h"
#include "node/Lighting.h"

namespace skiko {
namespace node {

class RenderNode;

class RenderNodeContext : public SkRefCnt {
public:
    RenderNodeContext(bool measureDrawBounds, bool snapshotCache);

    bool shouldMeasureDrawBounds() const { return this->measureDrawBounds; }
    // Whether the nodes created with this context keep an SkPicture snapshot of their
    // recorded content. A snapshot inlines the drawing of the nodes below it, so this
    // holds for the whole tree rather than for a single node.
    bool shouldUseSnapshotCache() const { return this->snapshotCache; }

    const LightGeometry& getLightGeometry() const { return this->lightGeometry; }
    const LightInfo& getLightInfo() const { return this->lightInfo; }
    void setLightingInfo(
        const LightGeometry& lightGeometry,
        const LightInfo& lightInfo
    );

private:
    LightGeometry lightGeometry{};
    LightInfo lightInfo{};
    bool measureDrawBounds;
    bool snapshotCache;
};

} // namespace node
} // namespace skiko
