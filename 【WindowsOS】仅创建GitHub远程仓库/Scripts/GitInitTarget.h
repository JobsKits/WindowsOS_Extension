// GitInitTarget.h | JobsGitInitializer
// Created by Jobs on 2026年12月21日，星期一.
#pragma once
#include <cstdint>
#include <string>
#include "ShortcutTarget.h"

namespace JobsGitInitializer {
struct Target {
    std::wstring path;
    std::uint32_t volume = 0;
    std::uint64_t index = 0;

    bool Matches(const Target& other) const {
        return !path.empty() && path == other.path && volume == other.volume && index == other.index;
    }
};

// 父仓内的普通子目录仍可独立建仓，Git 自身的元数据目录除外。
inline bool InsideGitMetadata(const std::wstring& path) {
    size_t start = 0;
    while (start < path.size()) {
        const auto end = path.find_first_of(L"\\/", start);
        if (JobsShortcutTarget::SamePath(path.substr(start, end - start), L".git")) return true;
        if (end == std::wstring::npos) break;
        start = end + 1;
    }
    return false;
}

// 只检查所选目录本层。权限不足或访问失败不能视为 .git 缺失。
template<class FolderProbe, class MissingCheck>
Target Candidate(const std::wstring& folder, FolderProbe snapshot, MissingCheck missing) {
    if (folder.empty() || InsideGitMetadata(folder)) return {};
    auto target = snapshot(folder);
    if (target.path.empty()) return {};
    const auto marker = folder + (folder.back() == L'\\' ? L".git" : L"\\.git");
    return missing(marker) ? target : Target{};
}
}
