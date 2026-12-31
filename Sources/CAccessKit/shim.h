// SPDX-License-Identifier: Apache-2.0
// AccessKit's C API (accesskit-c 0.24, tools/get-accesskit.sh) as Swift takes it. Its enums have typedefs of the same names and
// an action's data is a union, so what Swift needs of them goes through here as plain numbers.
#ifndef CACCESSKIT_SHIM_H
#define CACCESSKIT_SHIM_H

#include <accesskit.h>

static const uint8_t CAK_ROLE_WINDOW = ACCESSKIT_ROLE_WINDOW;
static const uint8_t CAK_ROLE_GENERIC_CONTAINER = ACCESSKIT_ROLE_GENERIC_CONTAINER;
static const uint8_t CAK_ROLE_GROUP = ACCESSKIT_ROLE_GROUP;
static const uint8_t CAK_ROLE_LABEL = ACCESSKIT_ROLE_LABEL;
static const uint8_t CAK_ROLE_IMAGE = ACCESSKIT_ROLE_IMAGE;
static const uint8_t CAK_ROLE_HEADING = ACCESSKIT_ROLE_HEADING;
static const uint8_t CAK_ROLE_LINK = ACCESSKIT_ROLE_LINK;
static const uint8_t CAK_ROLE_BUTTON = ACCESSKIT_ROLE_BUTTON;
static const uint8_t CAK_ROLE_CHECK_BOX = ACCESSKIT_ROLE_CHECK_BOX;
static const uint8_t CAK_ROLE_SWITCH = ACCESSKIT_ROLE_SWITCH;
static const uint8_t CAK_ROLE_RADIO_BUTTON = ACCESSKIT_ROLE_RADIO_BUTTON;
static const uint8_t CAK_ROLE_RADIO_GROUP = ACCESSKIT_ROLE_RADIO_GROUP;
static const uint8_t CAK_ROLE_TAB = ACCESSKIT_ROLE_TAB;
static const uint8_t CAK_ROLE_TAB_LIST = ACCESSKIT_ROLE_TAB_LIST;
static const uint8_t CAK_ROLE_COMBO_BOX = ACCESSKIT_ROLE_COMBO_BOX;
static const uint8_t CAK_ROLE_SPIN_BUTTON = ACCESSKIT_ROLE_SPIN_BUTTON;
static const uint8_t CAK_ROLE_SLIDER = ACCESSKIT_ROLE_SLIDER;
static const uint8_t CAK_ROLE_PROGRESS_INDICATOR = ACCESSKIT_ROLE_PROGRESS_INDICATOR;
static const uint8_t CAK_ROLE_TEXT_INPUT = ACCESSKIT_ROLE_TEXT_INPUT;
static const uint8_t CAK_ROLE_MULTILINE_TEXT_INPUT = ACCESSKIT_ROLE_MULTILINE_TEXT_INPUT;
static const uint8_t CAK_ROLE_PASSWORD_INPUT = ACCESSKIT_ROLE_PASSWORD_INPUT;
static const uint8_t CAK_ROLE_SEARCH_INPUT = ACCESSKIT_ROLE_SEARCH_INPUT;
static const uint8_t CAK_ROLE_TEXT_RUN = ACCESSKIT_ROLE_TEXT_RUN;
static const uint8_t CAK_ROLE_LIST = ACCESSKIT_ROLE_LIST;
static const uint8_t CAK_ROLE_LIST_ITEM = ACCESSKIT_ROLE_LIST_ITEM;
static const uint8_t CAK_ROLE_GRID = ACCESSKIT_ROLE_GRID;
static const uint8_t CAK_ROLE_DIALOG = ACCESSKIT_ROLE_DIALOG;

static const uint8_t CAK_ACTION_CLICK = ACCESSKIT_ACTION_CLICK;
static const uint8_t CAK_ACTION_FOCUS = ACCESSKIT_ACTION_FOCUS;
static const uint8_t CAK_ACTION_SET_VALUE = ACCESSKIT_ACTION_SET_VALUE;
static const uint8_t CAK_ACTION_SET_TEXT_SELECTION = ACCESSKIT_ACTION_SET_TEXT_SELECTION;
static const uint8_t CAK_ACTION_SCROLL_INTO_VIEW = ACCESSKIT_ACTION_SCROLL_INTO_VIEW;
static const uint8_t CAK_ACTION_SCROLL_UP = ACCESSKIT_ACTION_SCROLL_UP;
static const uint8_t CAK_ACTION_SCROLL_DOWN = ACCESSKIT_ACTION_SCROLL_DOWN;
static const uint8_t CAK_ACTION_SCROLL_LEFT = ACCESSKIT_ACTION_SCROLL_LEFT;
static const uint8_t CAK_ACTION_SCROLL_RIGHT = ACCESSKIT_ACTION_SCROLL_RIGHT;

static inline struct accesskit_node *cak_node_new(uint8_t role) { return accesskit_node_new(role); }
static inline void cak_node_add_action(struct accesskit_node *node, uint8_t action) { accesskit_node_add_action(node, action); }
// 0 off, 1 on, 2 mixed.
static inline void cak_node_set_toggled(struct accesskit_node *node, int toggled) {
    accesskit_node_set_toggled(node, toggled == 0 ? ACCESSKIT_TOGGLED_FALSE : toggled == 1 ? ACCESSKIT_TOGGLED_TRUE : ACCESSKIT_TOGGLED_MIXED);
}
static inline void cak_node_set_live(struct accesskit_node *node, bool assertive) {
    accesskit_node_set_live(node, assertive ? ACCESSKIT_LIVE_ASSERTIVE : ACCESSKIT_LIVE_POLITE);
}
static inline void cak_node_set_text_selection(struct accesskit_node *node, uint64_t anchor, size_t anchor_index, uint64_t focus, size_t focus_index) {
    struct accesskit_text_selection selection = {{anchor, anchor_index}, {focus, focus_index}};
    accesskit_node_set_text_selection(node, selection);
}

static inline uint8_t cak_request_action(const struct accesskit_action_request *r) { return r->action; }
static inline uint64_t cak_request_target(const struct accesskit_action_request *r) { return r->target_node; }
// The request's text, or NULL. It lives as long as the request.
static inline const char *cak_request_text(const struct accesskit_action_request *r) {
    return r->data.has_value && r->data.value.tag == ACCESSKIT_ACTION_DATA_VALUE ? r->data.value.value : NULL;
}
static inline bool cak_request_number(const struct accesskit_action_request *r, double *number) {
    if (!r->data.has_value || r->data.value.tag != ACCESSKIT_ACTION_DATA_NUMERIC_VALUE) return false;
    *number = r->data.value.numeric_value;
    return true;
}
static inline bool cak_request_selection(const struct accesskit_action_request *r, uint64_t *anchor, size_t *anchor_index, uint64_t *focus, size_t *focus_index) {
    if (!r->data.has_value || r->data.value.tag != ACCESSKIT_ACTION_DATA_SET_TEXT_SELECTION) return false;
    struct accesskit_text_selection s = r->data.value.set_text_selection;
    *anchor = s.anchor.node; *anchor_index = s.anchor.character_index;
    *focus = s.focus.node; *focus_index = s.focus.character_index;
    return true;
}

#endif
