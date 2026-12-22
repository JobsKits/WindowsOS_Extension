// FrontendMenu.h | JobsFrontendTools
// Created by Jobs on 2026年11月28日，星期六.
// 解析本包事务写入的菜单白名单，供 Explorer 查询和点击复核。
#ifndef JOBS_FRONTEND_MENU_H
#define JOBS_FRONTEND_MENU_H

#include "FrontendProject.h"
#include "PanelRowOrder.h"
#include <array>
#include <string>

namespace JobsFrontend {
#define JOBS_FRONTEND_WIDEN_IMPL(text) L##text
#define JOBS_FRONTEND_WIDEN(text) JOBS_FRONTEND_WIDEN_IMPL(text)
struct Category {
    Kind kind;
    const char* id;
    const wchar_t* wideId;
    const wchar_t* title;
};
static const std::array<Category, 5> Categories {{
#define JOBS_FRONTEND_KIND(kind, id, title) {Kind::kind, #id, JOBS_FRONTEND_WIDEN(#id), JOBS_FRONTEND_WIDEN(title)},
#define JOBS_FRONTEND_ACTION(id, title)
#define JOBS_FRONTEND_TOP_LEVEL_ACTION(kind, id, title)
#define JOBS_FRONTEND_OVERRIDE(kind, action, title)
#include "FrontendActionCatalog.h"
#undef JOBS_FRONTEND_KIND
#undef JOBS_FRONTEND_ACTION
#undef JOBS_FRONTEND_TOP_LEVEL_ACTION
#undef JOBS_FRONTEND_OVERRIDE
}};

struct MenuAction {
    const char* id;
    const wchar_t* wideId;
    const wchar_t* title;
    const char* topLevelGroup;
};
static constexpr std::array<MenuAction, 12> MenuActions {{
#define JOBS_FRONTEND_KIND(kind, id, title)
#define JOBS_FRONTEND_ACTION(id, title) {#id, JOBS_FRONTEND_WIDEN(#id), JOBS_FRONTEND_WIDEN(title), nullptr},
#define JOBS_FRONTEND_TOP_LEVEL_ACTION(kind, id, title) {#id, JOBS_FRONTEND_WIDEN(#id), JOBS_FRONTEND_WIDEN(title), #kind},
#define JOBS_FRONTEND_OVERRIDE(kind, action, title)
#include "FrontendActionCatalog.h"
#undef JOBS_FRONTEND_KIND
#undef JOBS_FRONTEND_ACTION
#undef JOBS_FRONTEND_TOP_LEVEL_ACTION
#undef JOBS_FRONTEND_OVERRIDE
}};

inline const wchar_t* MenuActionTitle(const Category& category, const MenuAction& action) {
#define JOBS_FRONTEND_KIND(kind, id, title)
#define JOBS_FRONTEND_ACTION(id, title)
#define JOBS_FRONTEND_TOP_LEVEL_ACTION(kind, id, title)
#define JOBS_FRONTEND_OVERRIDE(kind, actionId, title) if (std::string(category.id) == #kind && std::string(action.id) == #actionId) return JOBS_FRONTEND_WIDEN(title);
#include "FrontendActionCatalog.h"
#undef JOBS_FRONTEND_KIND
#undef JOBS_FRONTEND_ACTION
#undef JOBS_FRONTEND_TOP_LEVEL_ACTION
#undef JOBS_FRONTEND_OVERRIDE
#undef JOBS_FRONTEND_WIDEN
#undef JOBS_FRONTEND_WIDEN_IMPL
    return action.title;
}

inline size_t CategoryIndex(Kind kind) {
    for (size_t index = 0; index < Categories.size(); ++index) {
        if (Categories[index].kind == kind) return index;
    }
    return Categories.size();
}

using MenuSelection = std::array<std::array<bool, MenuActions.size()>, Categories.size()>;

struct VisibleMenuActions {
    std::array<size_t, MenuActions.size()> indices{};
    size_t count = 0;
};

inline VisibleMenuActions VisibleActions(const MenuSelection& selected, size_t group, const JobsPanelOrder::Order& order = {}) {
    VisibleMenuActions visible;
    for (size_t index = 0; index < MenuActions.size(); ++index) {
        if (selected[group][index]) visible.indices[visible.count++] = index;
    }
    if (!order.empty() && visible.count > 1) {
        const auto prefix = std::string("frontend-") + Categories[group].id + "-";
        std::stable_sort(visible.indices.begin(), visible.indices.begin() + visible.count, [&](size_t a, size_t b) {
            return JobsPanelOrder::Rank(order, prefix + MenuActions[a].id) < JobsPanelOrder::Rank(order, prefix + MenuActions[b].id);
        });
    }
    return visible;
}

inline bool ParseMenuState(const std::string& text, std::string& release, MenuSelection& selection) {
    static const std::string magic = "JobsFrontendTools-v1\n";
    if (text.size() > 65536 || text.compare(0, magic.size(), magic) != 0 ||
        text.find('\0') != std::string::npos || text.find('\r') != std::string::npos) return false;
    const size_t headerEnd = text.find('\n', magic.size());
    if (headerEnd == std::string::npos || headerEnd == magic.size()) return false;
    MenuSelection parsed{};
    for (size_t start = headerEnd + 1; start < text.size();) {
        const size_t end = text.find('\n', start);
        const auto id = text.substr(start, end == std::string::npos ? end : end - start);
        bool found = false;
        for (size_t group = 0; group < Categories.size(); ++group) {
            for (size_t action = 0; action < MenuActions.size(); ++action) {
                const auto& entry = MenuActions[action];
                if (entry.topLevelGroup && std::string(entry.topLevelGroup) != Categories[group].id) continue;
                if (id != std::string(Categories[group].id) + "-" + entry.id) continue;
                if (parsed[group][action]) return false;
                parsed[group][action] = true;
                found = true;
            }
        }
        if (!found) return false;
        if (end == std::string::npos) break;
        start = end + 1;
    }
    release = text.substr(magic.size(), headerEnd - magic.size());
    selection = parsed;
    return true;
}
}

#endif
