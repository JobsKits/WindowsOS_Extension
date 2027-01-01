// WebsiteTargetTests.cpp | WindowsOS@Extension
// Created by Jobs on 2026年12月28日，星期一.
#include "../../【WindowsOS】打开项目官网/Scripts/WebsiteTarget.h"
#include <cassert>
#include <iostream>
#include <map>

int main() {
    using namespace JobsProjectWebsite;
    const std::wstring folder = L"C:\\Demo 中文 [01] & 100%";
    const auto visible = folder + L"\\官网";
    const auto hidden = folder + L"\\.官网";
    std::map<std::wstring, std::uint64_t> dirs{{folder, 1}, {folder + L"\\docs\\官网", 2}};
    const auto isDirectory = [&](const std::wstring& path) { return dirs.count(path) > 0; };
    int probes = 0;
    const auto snapshot = [&](const std::wstring& path) {
        ++probes;
        return isDirectory(path) ? Target{path, 1, dirs.at(path)} : Target{};
    };
    const auto candidate = [&]() { return DirectWebsite(folder, isDirectory, snapshot); };
    assert(DirectWebsite(L"", isDirectory, snapshot).path.empty());
    assert(DirectWebsite(folder + L"\\file", isDirectory, snapshot).path.empty());
    assert(probes == 0);
    assert(candidate().path.empty());
    assert(probes == 2);
    dirs[visible] = 3;
    assert(candidate().path == visible);
    dirs[hidden] = 4;
    auto offered = candidate();
    assert(offered.path == hidden);
    assert(offered.Matches(candidate()));
    dirs[hidden] = 5;
    assert(!offered.Matches(candidate()));
    dirs.erase(visible);
    assert(candidate().path == hidden);
    dirs.erase(hidden);
    assert(!offered.Matches(candidate()));
    dirs[L"D:\\"] = 6;
    dirs[L"D:\\官网"] = 7;
    assert(DirectWebsite(L"D:\\", isDirectory, snapshot).path == L"D:\\官网");
    std::cout << "PASS: 12 website menu assertions\n";
}
