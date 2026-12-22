// GitPushTarget.h | JobsGitPusher
// Created by Jobs on 2026年12月21日，星期一.
#pragma once
#include <cstdint>
#include <string>
#include "GitRepository.h"

namespace JobsGitPusher {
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
