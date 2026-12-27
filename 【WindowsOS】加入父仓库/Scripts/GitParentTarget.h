// GitParentTarget.h | JobsGitParent
// Created by Jobs on 2026年12月24日，星期四.
#pragma once
#include <cstdint>
#include <string>
#include "GitRepository.h"

namespace JobsGitParent {
struct Target {
    std::wstring path;
    std::uint32_t volume = 0;
    std::uint64_t index = 0;

    bool Matches(const Target& other) const {
        return !path.empty() && path == other.path && volume == other.volume && index == other.index;
    }
};

template<class FolderProbe>
Target Candidate(const std::wstring& folder, FolderProbe snapshot, const JobsGit::Files& files) {
    if (!JobsGit::WorkingTreeRoot(files, folder)) return {};
    return snapshot(folder);
}
}
