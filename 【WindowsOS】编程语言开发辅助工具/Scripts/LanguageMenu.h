// LanguageMenu.h | JobsLanguageTools
// Created by Jobs on 2026年12月21日，星期一.
#pragma once
#include <algorithm>
#include <array>
#include "LanguageProject.h"
#include "LanguageLabels.h"

namespace JobsLanguage {
struct Category { Kind kind; const wchar_t* name; const wchar_t* title; };
struct MenuAction { Kind kind; const char* id; const wchar_t* wideId; const wchar_t* title; };
#define JOBS_LANGUAGE_WIDE_IMPL(text) L##text
#define JOBS_LANGUAGE_WIDE(text) JOBS_LANGUAGE_WIDE_IMPL(text)
static constexpr Category Categories[] = {
#define JOBS_LANGUAGE_GROUP(kind, title) {Kind::kind, JOBS_LANGUAGE_WIDE(#kind), JOBS_LANGUAGE_WIDE(title)},
#define JOBS_LANGUAGE_ACTION(kind, action, title)
#include "LanguageActionCatalog.h"
#undef JOBS_LANGUAGE_GROUP
#undef JOBS_LANGUAGE_ACTION
};
static constexpr MenuAction MenuActions[] = {
#define JOBS_LANGUAGE_GROUP(kind, title)
#define JOBS_LANGUAGE_ACTION(kind, action, title) {Kind::kind, #kind "-" #action, JOBS_LANGUAGE_WIDE(#kind) L"-" JOBS_LANGUAGE_WIDE(#action), JOBS_LANGUAGE_WIDE(title)},
#include "LanguageActionCatalog.h"
#undef JOBS_LANGUAGE_GROUP
#undef JOBS_LANGUAGE_ACTION
#undef JOBS_LANGUAGE_WIDE
#undef JOBS_LANGUAGE_WIDE_IMPL
};

constexpr size_t ActionCount = sizeof(MenuActions) / sizeof(MenuActions[0]);
using MenuSelection = std::array<bool, ActionCount>;

inline Kinds EnabledKinds(const MenuSelection& selected) {
    Kinds result = 0;
    for (size_t i = 0; i < ActionCount; ++i) {
        if (selected[i]) result |= Bit(MenuActions[i].kind);
    }
    return result;
}

inline std::vector<size_t> VisibleActions(Kinds kinds, const MenuSelection& selected) {
    std::vector<size_t> visible;
    for (size_t i = 0; i < ActionCount; ++i) {
        if (selected[i] && (kinds & Bit(MenuActions[i].kind))) visible.push_back(i);
    }
    return visible;
}

// 位置偏好不能添加动作。仅对同语言、已显示的命令重新排列，未知旧项忽略。
inline bool ApplyOrder(const std::string& text, Kind kind, std::vector<size_t>& visible) {
    const std::string header = "JobsLanguageOrder-v1\n";
    if (text.size() > 4096 || text.compare(0, header.size(), header) != 0) return false;
    std::array<size_t, ActionCount> rank;
    rank.fill(ActionCount);
    size_t next = 0;
    for (size_t pos = header.size(); pos < text.size();) {
        const auto end = text.find('\n',pos);
        const auto id = text.substr(pos,end-pos);
        if (id.empty() || id.find_first_not_of("abcdefghijklmnopqrstuvwxyz-") != std::string::npos) return false;
        for (size_t i = 0; i < ActionCount; ++i) {
            if (id != MenuActions[i].id) continue;
            if (MenuActions[i].kind != kind || rank[i] != ActionCount) return false;
            rank[i] = next++;
            break;
        }
        if (end == std::string::npos) break;
        pos = end+1;
    }
    std::vector<size_t> group;
    for (const auto i : visible) {
        if (MenuActions[i].kind == kind) group.push_back(i);
    }
    std::stable_sort(group.begin(),group.end(),[&](size_t a, size_t b) { return rank[a] < rank[b]; });
    auto item = group.begin();
    for (auto& index : visible) {
        if (MenuActions[index].kind == kind) index = *item++;
    }
    return true;
}

inline bool ParseMenuState(const std::string& text, std::string& release, MenuSelection& selection) {
    static const std::string magic = "JobsLanguageTools-v1\n";
    if (text.size() > 65536 || text.compare(0, magic.size(), magic) != 0 ||
        text.find('\0') != std::string::npos || text.find('\r') != std::string::npos) return false;
    const size_t headerEnd = text.find('\n', magic.size());
    if (headerEnd == std::string::npos || headerEnd == magic.size()) return false;
    MenuSelection parsed{};
    for (size_t start = headerEnd + 1; start < text.size();) {
        const size_t end = text.find('\n', start);
        const auto id = text.substr(start, end == std::string::npos ? end : end - start);
        size_t index = 0;
        while (index < ActionCount && id != MenuActions[index].id) ++index;
        if (index == ActionCount || parsed[index]) return false;
        parsed[index] = true;
        if (end == std::string::npos) break;
        start = end + 1;
    }
    if (!EnabledKinds(parsed)) return false;
    release = text.substr(magic.size(), headerEnd - magic.size());
    selection = parsed;
    return true;
}
}
