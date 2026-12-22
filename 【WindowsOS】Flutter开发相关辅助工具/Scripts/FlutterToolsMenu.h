#pragma once
#include "PanelRowOrder.h"
#include <array>
#include <string>
#include <vector>
namespace JobsFlutterTools {
struct Entry { const wchar_t* action; const wchar_t* label; };
static const Entry Entries[] = {
    {L"run", L"▶️ 从终端运行 Flutter 项目"},
    {L"pub-get", L"📥 拉取 Flutter Pub 依赖"},
    {L"android-dependencies", L"🤖 拉取 Android 原生依赖"},
    {L"ohos-dependencies", L"🕊️ 拉取 OpenHarmony 依赖"},
    {L"native-dependencies", L"🧱 准备原生库与构建依赖（组合操作）"},
    {L"flutter-precache", L"🗃️ 下载Flutter平台资源"},
    {L"web-dependencies", L"🌐 拉取 Web 工程依赖"},
    {L"extract", L"🧩 提取 Flutter Pub 依赖"},
    {L"import-dependencies", L"📤 导入 Flutter Pub 依赖"},
    {L"export-gradle-dependencies", L"🧩 提取 Gradle 分发与依赖缓存"},
    {L"import-gradle-dependencies", L"📤 导入 Gradle 分发与依赖缓存"},
    {L"export-ohos-dependencies", L"🧩 提取 OpenHarmony 依赖"},
    {L"import-ohos-dependencies", L"📤 导入 OpenHarmony 依赖"},
    {L"export-native-dependencies", L"🧩 提取 原生构建缓存"},
    {L"import-native-dependencies", L"📤 导入 原生构建缓存"},
    {L"export-precache-dependencies", L"🧩 提取 Flutter 平台资源"},
    {L"import-precache-dependencies", L"📤 导入 Flutter 平台资源"},
    {L"export-web-dependencies", L"🧩 提取 Web 依赖"},
    {L"import-web-dependencies", L"📤 导入 Web 依赖"},
    {L"sdk-version", L"🔎 查看当前Flutter项目工程的SDK版本"},
    {L"sdk-manage", L"🔀 安装/切换Flutter SDK"},
    {L"ohos-sdk-manage", L"🕊️ 安装/切换Flutter@OpenHarmony SDK"},
    {L"java-manage", L"☕ 安装/切换Java SDK"},
    {L"gradle-download", L"📚 下载Gradled分发与构建插件"},
    {L"project-setup", L"🚀 一键配置 Flutter 项目"},
    {L"package", L"📦 Flutter打包"},
    {L"build-harmony", L"📦 打包鸿蒙（HAP + APP）"},
    {L"codegen", L"⚙️ Flutter自动化生产代码"},
    {L"native-doctor", L"🧑‍⚕️ 原生Flutter项目体检"},
    {L"harmony-doctor", L"💓 OpenHarmony Flutter 环境体检"},
    {L"maintenance", L"🧹 Flutter清理维护"},
    {L"repair-android", L"🩹 修复 Android SDK / platforms 缺失"},
    {L"repair-imports", L"🈶 修复 Flutter 项目中文路径"},
    {L"repair-namespace", L"🏷️ 修复 Flutter 插件 namespace"},
    {L"export-private-dependencies", L"🔐 提取Flutter项目工程私库依赖"},
    {L"import-private-dependencies", L"📥 导入Flutter项目工程私库依赖"},
    {L"export-all-dependencies", L"🚚 一键提取 Flutter 依赖"},
    {L"import-all-dependencies", L"🚚 一键导入 Flutter 依赖"},
    {L"upgrade-dependencies", L"🔄 升级全部适用依赖"},
    {L"upgrade-pub", L"📦 升级 Flutter Pub 依赖"},
    {L"upgrade-android", L"🤖 升级 Android 依赖"},
    {L"upgrade-harmony", L"🕊️ 升级 OpenHarmony 依赖"},
    {L"upgrade-web", L"🌐 升级 Web / JavaScript 依赖"},
    {L"upgrade-windows", L"🪟 升级 Windows 依赖"},
    {L"upgrade-native", L"🧱 升级原生清单依赖"},
    {L"android-doctor", L"🤖 Android Flutter 环境体检"},
    {L"ios-doctor", L"🍏 iOS Flutter 环境体检"},
    {L"web-doctor", L"🌐 Web Flutter 环境体检"},
    {L"macos-doctor", L"💻 macOS Flutter 环境体检"},
    {L"windows-doctor", L"🪟 Windows Flutter 环境体检"},
    {L"linux-doctor", L"🐧 Linux Flutter 环境体检"},
    {L"repair-package-imports", L"🔤 修复 Dart 相对 import 为 package 引用"},
    {L"clean-build-artifacts", L"🗑️ 清理当前 Flutter 项目构建产物"},
    {L"upgrade-linux", L"🐧 升级 Linux 依赖"},
    {L"package-android", L"🤖 打包 Android"},
};
static const unsigned Count = sizeof(Entries) / sizeof(Entries[0]);
using Selection = std::array<bool, Count>;
// 原生子命令各有固定偏移。flutter clean 单独授权，其余维护命令共用一个开关。
static const Entry MaintenanceCommands[] = {
    {L"maint-global", L"🗑️ 清空全局缓存（flutter pub cache clean）"},
    {L"maint-clean", L"🧹 清理构建产物（flutter clean）"},
    {L"maint-ios", L"🍏 清理 iOS 构建产物"},
    {L"maint-android", L"🤖 清理 Android 构建产物"},
    {L"maint-ohos", L"🕊️ 清理鸿蒙构建产物"},
    {L"maint-web", L"🌐 清理 Web 构建产物"},
    {L"maint-macos", L"💻 清理 macOS 构建产物"},
    {L"maint-windows", L"🪟 清理 Windows 构建产物"},
    {L"maint-linux", L"🐧 清理 Linux 构建产物"},
    {L"maint-clean-get", L"♻️ 清理构建产物后拉取依赖（flutter clean → flutter pub get）"},
    {L"maint-get", L"📥 刷新依赖（flutter pub get）"},
    {L"maint-upgrade", L"⬆️ 升级项目依赖（pub upgrade --major-versions）"},
    {L"maint-repair", L"🛠️ 修复全局缓存（flutter pub cache repair）"},
    {L"maint-pub", L"📦 清理 Pub 共享下载缓存（多个项目共用的下载包）"},
    {L"maint-gradle", L"🧱 清理 Gradle 共享缓存（多个项目共用的构建依赖）"},
    {L"maint-sdk", L"🧰 清理 FVM SDK 共享缓存（同版本项目共用的引擎产物，保留 Dart SDK）"},
};
static const unsigned CommandCount = Count + sizeof(MaintenanceCommands) / sizeof(MaintenanceCommands[0]);
inline unsigned ActionIndex(const std::wstring& action) {
    for (unsigned index = 0; index < Count; ++index) {
        if (action == Entries[index].action) return index;
    }
    return Count;
}
static const unsigned MaintenanceIndex = ActionIndex(L"maintenance");
static const unsigned CleanIndex = ActionIndex(L"clean-build-artifacts");
inline unsigned InstallationIndex(unsigned command) {
    if (command >= CommandCount) return Count;
    if (command < Count) return command;
    return std::wstring(MaintenanceCommands[command - Count].action) == L"maint-clean" ? CleanIndex : MaintenanceIndex;
}
inline const Entry* CommandEntry(unsigned command) {
    if (command == MaintenanceIndex || command == CleanIndex || command >= CommandCount) return nullptr;
    return command < Count ? &Entries[command] : &MaintenanceCommands[command - Count];
}
// 菜单对合法 Flutter 根目录展示已选动作；鸿蒙适配检查保留在点击和构建层。
inline bool IsActionVisible(unsigned index) {
    return index < Count && index != MaintenanceIndex && index != CleanIndex;
}
inline bool IsActionAvailable(unsigned index, bool harmonyProject) {
    return index < Count && (std::wstring(Entries[index].action) != L"build-harmony" || harmonyProject);
}
enum MenuGroup : unsigned {
    Development = 0, Doctors = 1, Repairs = 2, FetchDependencies = 3,
    ExportDependencies = 4, ImportDependencies = 5, Runtime = 6, Resources = 7,
    UpgradeDependencies = 8, Maintenance = 9, GroupCount = 10
};
inline const wchar_t* GroupLabel(unsigned group) {
    static const wchar_t* labels[] = {
        L"🦋 Flutter 开发辅助", L"🏥 Flutter项目体检", L"🔧 Flutter 项目修复",
        L"📥 拉取Flutter项目工程相关依赖", L"🧩 提取Flutter项目工程依赖",
        L"📤 导入Flutter项目工程依赖", L"🔀 安装/切换Flutter运行环境", L"🧱 Flutter 资源与构建依赖",
        L"⬆️ 升级 Flutter 项目依赖", Entries[MaintenanceIndex].label
    };
    return group < GroupCount ? labels[group] : L"";
}
inline unsigned ActionGroup(unsigned index) {
    if (index >= Count) return GroupCount;
    if (index == MaintenanceIndex || index == CleanIndex) return Maintenance;
    const std::wstring action(Entries[index].action);
    if (action.compare(0, 8, L"upgrade-") == 0) return UpgradeDependencies;
    if (action == L"pub-get" || action == L"android-dependencies" || action == L"ohos-dependencies" || action == L"web-dependencies") return FetchDependencies;
    if (action == L"extract" || action.compare(0, 7, L"export-") == 0) return ExportDependencies;
    if (action == L"import-dependencies" || action.compare(0, 7, L"import-") == 0) return ImportDependencies;
    if (action == L"sdk-manage" || action == L"ohos-sdk-manage" || action == L"java-manage") return Runtime;
    if (action == L"gradle-download" || action == L"flutter-precache" || action == L"native-dependencies") return Resources;
    if (action == L"sdk-version" || (action.size() > 7 && action.compare(action.size() - 7, 7, L"-doctor") == 0)) return Doctors;
    return action.compare(0, 7, L"repair-") == 0 ? Repairs : Development;
}
// 显示排序独立于原 command offset；已安装动作和旧 URL 的标识保持稳定。
inline size_t DisplayRank(const JobsPanelOrder::Order& order, unsigned command) {
    const std::wstring action(Entries[InstallationIndex(command)].action);
    return JobsPanelOrder::Rank(order, "flutter-" + std::string(action.begin(), action.end()));
}
inline std::vector<unsigned> SelectedGroupEntries(unsigned group, const Selection& selected, const JobsPanelOrder::Order& order = {}) {
    std::vector<unsigned> result;
    if (group == Maintenance) {
        for (unsigned command = Count; command < CommandCount; ++command) {
            if (selected[InstallationIndex(command)]) result.push_back(command);
        }
    } else if (group == ExportDependencies || group == ImportDependencies) {
        const auto combined = ActionIndex(group == ExportDependencies ? L"export-all-dependencies" : L"import-all-dependencies");
        if (combined < Count && selected[combined]) result.push_back(combined);
        const auto first = ActionIndex(group == ExportDependencies ? L"extract" : L"import-dependencies");
        const auto second = ActionIndex(group == ExportDependencies ? L"export-private-dependencies" : L"import-private-dependencies");
        for (const auto index : {first, second}) {
            if (index < Count && selected[index]) result.push_back(index);
        }
        for (unsigned index = 0; index < Count; ++index) {
            if (index != combined && index != first && index != second && selected[index] && ActionGroup(index) == group) result.push_back(index);
        }
    } else if (group == Resources) {
        for (const auto action : {L"gradle-download", L"flutter-precache", L"native-dependencies"}) {
            const auto index = ActionIndex(action);
            if (index < Count && selected[index] && IsActionVisible(index)) result.push_back(index);
        }
    } else {
        for (unsigned index = 0; index < Count; ++index) {
            if (selected[index] && IsActionVisible(index) && ActionGroup(index) == group) result.push_back(index);
        }
    }
    if (!order.empty()) {
        std::stable_sort(result.begin(), result.end(), [&](unsigned a, unsigned b) {
            return DisplayRank(order, a) < DisplayRank(order, b);
        });
    }
    return result;
}
struct MenuNode { bool group; unsigned value; };
inline std::vector<MenuNode> DevelopmentLayout(const Selection& selected, const JobsPanelOrder::Order& order = {}) {
    std::vector<MenuNode> result;
    const auto leaf = [&](const wchar_t* action) {
        const auto index = ActionIndex(action);
        if (index < Count && selected[index] && IsActionVisible(index)) result.push_back({false, index});
    };
    const auto parent = [&](unsigned group) {
        if (!SelectedGroupEntries(group, selected).empty()) result.push_back({true, group});
    };
    leaf(L"run");
    parent(FetchDependencies);
    parent(UpgradeDependencies);
    parent(ExportDependencies);
    parent(ImportDependencies);
    parent(Runtime);
    parent(Resources);
    leaf(L"project-setup");
    leaf(L"package");
    leaf(L"package-android");
    leaf(L"build-harmony");
    leaf(L"codegen");
    parent(Doctors);
    parent(Maintenance);
    // 叶子和维护菜单共用面板的开发区，保留其它分类的固定位置。
    if (!order.empty()) {
        const auto movable = [](MenuNode node) { return !node.group || node.value == Maintenance; };
        const auto rank = [&](MenuNode node) {
            if (!node.group) return DisplayRank(order, node.value);
            return std::min(selected[MaintenanceIndex] ? DisplayRank(order, MaintenanceIndex) : order.size(),
                            selected[CleanIndex] ? DisplayRank(order, CleanIndex) : order.size());
        };
        std::vector<MenuNode> sorted;
        for (const auto node : result) if (movable(node)) sorted.push_back(node);
        std::stable_sort(sorted.begin(), sorted.end(), [&](MenuNode a, MenuNode b) { return rank(a) < rank(b); });
        auto next = sorted.begin();
        for (auto& node : result) if (movable(node)) node = *next++;
    }
    return result;
}
// 安装器写入固定 ASCII 动作表；损坏配置不回退为全部启用。
inline bool ParseSelection(const std::string& text, Selection& selected) {
    selected.fill(false);
    if (text.empty() || text.size() > 4096) return false;
    size_t start = 0;
    while (start < text.size()) {
        const size_t end = text.find('\n', start);
        std::string token = text.substr(start, end == std::string::npos ? end : end - start);
        if (!token.empty() && token.back() == '\r') token.pop_back();
        bool found = false;
        for (unsigned index = 0; index < Count; ++index) {
            const std::wstring wide(Entries[index].action);
            if (token == std::string(wide.begin(), wide.end())) {
                if (selected[index]) return false;
                selected[index] = true;
                found = true;
                break;
            }
        }
        if (!found) return false;
        if (end == std::string::npos) break;
        start = end + 1;
    }
    return true;
}
inline bool ParseMenuState(const std::string& text, std::string& release, Selection& selected) {
    selected.fill(false);
    release.clear();
    const std::string version = "JobsFlutterTools-v1\n";
    if (text.size() > 65536 || text.compare(0, version.size(), version) != 0) return false;
    const auto end = text.find('\n', version.size());
    if (end == std::string::npos || end == version.size()) return false;
    release = text.substr(version.size(), end - version.size());
    for (unsigned char c : release) { if (c < 32) return false; }
    return ParseSelection(text.substr(end + 1), selected);
}
}
