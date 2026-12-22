// FrontendProjectProbe.cpp | JobsFrontendTools
// Created by Jobs on 2026年11月28日，星期六.

#include <cassert>
#include <map>
#include "../【WindowsOS】前端开发相关辅助工具/Scripts/FrontendMenu.h"

using JobsFrontend::Kind;

int main() {
    const std::wstring root = L"C:\\前端 演示";
    std::map<std::wstring, std::string> metadata;
    std::vector<std::wstring> entries;
    JobsFrontend::Files files {
        [&](const std::wstring& path) {
            if (path == root || path == root + L"\\feature") return 1;
            return metadata.count(path) ? 0 : -1;
        },
        [&](const std::wstring&, std::vector<std::wstring>& names) {
            names = entries;
            return true;
        },
        [&](const std::wstring& path, std::string& text) {
            const auto match = metadata.find(path);
            if (match == metadata.end()) return false;
            text = match->second;
            return true;
        }
    };
    const auto add = [&](const std::wstring& name, const std::string& contents = "") {
        metadata[root + L"\\" + name] = contents;
    };
    const auto detect = [&]() { return JobsFrontend::Detect(files, root); };

    assert(detect() == Kind::None);
    add(L"package.json", R"({"dependencies":{"express":"1"},"scripts":{"dev":"node api.js"}})");
    assert(detect() == Kind::None);
    add(L"package.json", R"({"description":"dependencies: react-native","custom":{"dependencies":{"expo":"1"}}})");
    assert(detect() == Kind::None);
    add(L"package.json", R"({"dependencies":{"expo":"1"}} broken)");
    assert(detect() == Kind::None);
    add(L"package.json", R"({"devDependencies":{"v\u0069te":"1"}})");
    assert(detect() == Kind::Web);

    add(L"index.html");
    add(L"package.json", R"({"devDependencies":{"vite":"1"},"dependencies":{"react-native":"0.88"}})");
    assert(detect() == Kind::RN);
    add(L"build.gradle", "plugins { id 'com.android.application' }");
    assert(detect() == Kind::RN);
    add(L"oh-package.json5");
    add(L"build-profile.json5");
    assert(detect() == Kind::RN);
    add(L"src\\pages.json");
    add(L"src\\manifest.json");
    assert(detect() == Kind::UniApp);
    add(L"pubspec.yaml", "dependencies:\n  flutter:\n    sdk: flutter\n");
    assert(detect() == Kind::None);
    add(L"pubspec.yaml", "flutter:\n  uses-material-design: true\n");
    assert(detect() == Kind::None);

    metadata.clear();
    add(L"oh-package.json5");
    add(L"build-profile.json5");
    assert(detect() == Kind::Harmony);

    metadata.clear();
    add(L"settings.gradle.kts", "// id(\"com.android.application\")");
    assert(detect() == Kind::None);
    add(L"settings.gradle.kts", "plugins { id(\"com.android.application\") version \"8\" apply false }");
    assert(detect() == Kind::Android);

    metadata.clear();
    add(L"settings.gradle.kts");
    add(L"build.gradle", "buildscript { dependencies { classpath 'com.android.tools.build:gradle:8.0' } }");
    assert(detect() == Kind::Android);
    metadata.clear();
    add(L"settings.gradle.kts");
    add(L"feature\\src\\main\\AndroidManifest.xml");
    entries = {L"feature"};
    assert(detect() == Kind::Android);
    assert(JobsFrontend::Detect(files, root + L"\\file") == Kind::None);

    metadata.clear();
    add(L"vite.config.mts");
    assert(detect() == Kind::Web);
    metadata.clear();
    add(L"index.html");
    assert(detect() == Kind::Web);
    add(L"package.json", R"({"private":true,"dependencies":{"@dcloudio/uni-app":"1","expo":"1"}})");
    assert(detect() == Kind::UniApp);

    JobsFrontend::MenuSelection selected{};
    std::string release;
    const std::string header = "JobsFrontendTools-v1\nC:\\测试 Project\\release\n";
    assert(JobsFrontend::ParseMenuState(header + "rn-run\nweb-clean\nuniapp-upgrade", release, selected));
    assert(release == "C:\\测试 Project\\release");
    assert(selected[JobsFrontend::CategoryIndex(Kind::RN)][1]);
    assert(!selected[JobsFrontend::CategoryIndex(Kind::RN)][2]);
    assert(selected[JobsFrontend::CategoryIndex(Kind::Web)][9]);
    assert(selected[JobsFrontend::CategoryIndex(Kind::UniApp)][6]);
    assert(!selected[JobsFrontend::CategoryIndex(Kind::Harmony)][1]);
    assert(JobsFrontend::ParseMenuState(header + "rn-run\nrn-clean", release, selected));
    const auto visible = JobsFrontend::VisibleActions(selected, JobsFrontend::CategoryIndex(Kind::RN));
    assert(visible.count == 2 && visible.indices[0] == 1 && visible.indices[1] == 9);
    assert(JobsFrontend::VisibleActions(selected, JobsFrontend::CategoryIndex(Kind::Android)).count == 0);
    const auto rn = JobsFrontend::CategoryIndex(Kind::RN);
    const auto order = JobsPanelOrder::Parse("JobsPanelOrder-v1\nfrontend-rn-clean\nfrontend-rn-setup\nfrontend-rn-run");
    const auto reordered = JobsFrontend::VisibleActions(selected, rn, order);
    assert(reordered.count == 2 && reordered.indices[0] == 9 && reordered.indices[1] == 1);
    assert(JobsFrontend::ParseMenuState(header + "rn-project-setup", release, selected));
    const auto setupOnly = JobsFrontend::VisibleActions(selected, rn);
    assert(setupOnly.count == 1);
    const auto& rnSetup = JobsFrontend::MenuActions[setupOnly.indices[0]];
    assert(std::string(rnSetup.topLevelGroup) == "rn");
    assert(std::wstring(JobsFrontend::MenuActionTitle(JobsFrontend::Categories[rn], rnSetup)) == L"🚀 一键配置 RN 项目");
    assert(!JobsFrontend::ParseMenuState(header + "web-project-setup", release, selected));
    const auto harmony = JobsFrontend::CategoryIndex(Kind::Harmony);
    assert(JobsFrontend::ParseMenuState(header + "harmony-open-deveco", release, selected));
    const auto launchOnly = JobsFrontend::VisibleActions(selected, harmony);
    assert(launchOnly.count == 1);
    const auto& openDevEco = JobsFrontend::MenuActions[launchOnly.indices[0]];
    assert(std::string(openDevEco.topLevelGroup) == "harmony");
    assert(std::wstring(JobsFrontend::MenuActionTitle(JobsFrontend::Categories[harmony], openDevEco)) == L"🛠️ 用 DevEco-Studio 打开");
    assert(JobsFrontend::VisibleActions(selected, JobsFrontend::CategoryIndex(Kind::Android)).count == 0);
    assert(JobsFrontend::ParseMenuState(header + "harmony-run\nharmony-open-deveco", release, selected));
    const auto harmonyActions = JobsFrontend::VisibleActions(selected, harmony);
    assert(harmonyActions.count == 2);
    assert(JobsFrontend::MenuActions[harmonyActions.indices[0]].topLevelGroup == nullptr);
    assert(JobsFrontend::MenuActions[harmonyActions.indices[1]].topLevelGroup != nullptr);
    assert(!JobsFrontend::ParseMenuState(header + "android-open-deveco", release, selected));
    assert(!JobsFrontend::ParseMenuState(header + "rn-run\nrn-run", release, selected));
    assert(!JobsFrontend::ParseMenuState(header + "rn-cleanup", release, selected));
    assert(!JobsFrontend::ParseMenuState("JobsFrontendTools-v1\n", release, selected));
    assert(JobsFrontend::ParseMenuState(header, release, selected));
    assert(!selected[JobsFrontend::CategoryIndex(Kind::RN)][1]);
}
