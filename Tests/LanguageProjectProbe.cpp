// LanguageProjectProbe.cpp | JobsLanguageTools
// Created by Jobs on 2026年12月21日，星期一.
#include <cassert>
#include <map>
#include <set>
#include "../【WindowsOS】编程语言开发辅助工具/Scripts/LanguageMenu.h"

using namespace JobsLanguage;

int main() {
    const std::wstring root = L"C:\\中文项目 100%! &";
    std::map<std::wstring, std::string> files;
    std::set<std::wstring> folders{root};
    const auto put = [&](const wchar_t* file, const char* body="") { files[Join(root, file)] = body; };
    size_t reads = 0;
    Files fixture {
        [&](const std::wstring& p) { return folders.count(p) ? 1 : files.count(p) ? 0 : -1; },
        [&](const std::wstring& dir, std::vector<std::wstring>& names) {
            for (const auto& file : files) {
                const auto slash = file.first.rfind(L'\\');
                if (file.first.substr(0, slash) == dir) names.push_back(file.first.substr(slash+1));
            }
            return true;
        },
        [&](const std::wstring& p, std::string& text) {
            ++reads;
            if (!files.count(p)) return false;
            text = files[p];
            return true;
        }
    };
    const auto detect = [&] { return Detect(fixture, root, ~0u); };
    put(L"main.rs"); put(L"app.py"); put(L"file.go"); put(L"main.cpp"); put(L"hello.rb"); put(L"Foo.java");
    assert(!detect());
    files.clear();
    for (const auto& marker : std::map<std::wstring, Kind>{
        {L"Cargo.toml", Kind::rust}, {L"go.mod", Kind::go}, {L"pom.xml", Kind::java},
        {L"Gemfile", Kind::ruby}, {L"Rakefile", Kind::ruby}, {L"pyproject.toml", Kind::python},
        {L"requirements.txt", Kind::python}, {L"setup.py", Kind::python}, {L"Pipfile", Kind::python}}) {
        put(marker.first.c_str());
        assert(detect() == Bit(marker.second));
        assert(!Detect(fixture, Join(root, marker.first), ~0u));
        files.clear();
    }
    assert(reads == 0);
    folders.insert(Join(root, L"Cargo.toml"));
    assert(!detect());
    folders.erase(Join(root, L"Cargo.toml"));
    folders.insert(Join(root, L"src"));
    put(L"Cargo.toml"); put(L"go.mod"); put(L"requirements.txt"); put(L"Gemfile");
    put(L"build.gradle.kts", "plugins { java }");
    put(L"CMakeLists.txt","project(Foo LANGUAGES C CXX)");
    assert(!Detect(fixture, Join(root,L"src"), ~0u));
    assert(Detect(fixture, root, Bit(Kind::rust)) == Bit(Kind::rust) && reads == 0);
    assert(detect() == 127);
    files.clear();
    put(L"build.gradle","// id 'java'\n/* plugins { java } */\nplugins { id 'kotlin' }");
    assert(!detect());
    put(L"build.gradle","println \"id 'java'\"");
    assert(!detect());
    put(L"build.gradle","val url = \"https://example.org\"; plugins { java }");
    assert(detect() == Bit(Kind::java));
    for (const auto* text : {"plugins { id 'java' }", "plugins { id(\"java-library\") }", "plugins { `java-library` }",
                             "apply plugin: 'java'", "plugins { application }"}) {
        put(L"build.gradle",text);
        assert(detect() == Bit(Kind::java));
    }
    put(L"build.gradle","task hello");
    folders.insert(Join(root,L"src\\main\\java"));
    assert(detect() == Bit(Kind::java));
    put(L"build.gradle.kts","plugins { alias(libs.plugins.android.application) }");
    assert(!detect());
    put(L"build.gradle.kts","id 'com.android.library'");
    assert(!detect());
    files.clear();
    put(L"CMakeLists.txt","# project(test CXX)\nproject(C)\n#[[main.c]]");
    assert(!detect());
    put(L"CMakeLists.txt","#[=[\nproject(Example LANGUAGES CXX)\nadd_executable(app main.c)\n]=]");
    assert(!detect());
    put(L"CMakeLists.txt","project(Bar DESCRIPTION C LANGUAGES NONE)");
    assert(!detect());
    put(L"CMakeLists.txt","project(\"lib#1\" LANGUAGES C)");
    assert(detect() == Bit(Kind::c));
    put(L"CMakeLists.txt","\xef\xbb\xbfproject(\"C tools\" VERSION 1.0 LANGUAGES\nCXX)");
    assert(detect() == Bit(Kind::cpp));
    put(L"CMakeLists.txt","enable_language(C)\n# main.cc");
    assert(detect() == Bit(Kind::c));
    put(L"CMakeLists.txt","project(foo)\nadd_executable(foo src/thing.cxx)");
    assert(detect() == Bit(Kind::cpp));
    put(L"src\\foo.c");
    assert(detect() == (Bit(Kind::c) | Bit(Kind::cpp)));
    put(L"CMakeLists.txt","project(C NONE)");
    put(L"src\\subdir\\foo.cpp");
    assert(detect() == Bit(Kind::c));
    put(L"foo.CC");
    assert(detect() == (Bit(Kind::c) | Bit(Kind::cpp)));
    std::string release;
    MenuSelection selected{};
    const std::string header = "JobsLanguageTools-v1\nrelease\n";
    assert(!ParseMenuState(header,release,selected));
    assert(!ParseMenuState(header+"rust-run\nrust-run",release,selected));
    assert(!ParseMenuState(header+"python-clean",release,selected));
    assert(!ParseMenuState(header+"rust-run\r\n",release,selected));
    assert(ParseMenuState(header+"rust-run\nc-test\ncpp-release",release,selected));
    const auto visible = VisibleActions(detect(), selected);
    assert(visible.size() == 2);
    assert(std::string(MenuActions[visible[0]].id) == "cpp-release");
    assert(std::string(MenuActions[visible[1]].id) == "c-test");
    assert(ActionCount == 52);
    std::string text = header;
    for (const auto& action : MenuActions) {
        text += std::string(action.id) + "\n";
        for (size_t i = 1; i < 10; ++i) {
            assert(std::wstring(Title(action.title,i)) != action.title || i == 1);
        }
    }
    assert(ParseMenuState(text,release,selected));
    assert(VisibleActions(EnabledKinds(selected),selected).size() == 52);
    assert(VisibleActions(Bit(Kind::rust),selected).size() == 11);
    assert(VisibleActions(0,selected).empty());
    auto ordered = VisibleActions(Bit(Kind::rust) | Bit(Kind::python),selected);
    const auto before = ordered;
    const std::string order = "JobsLanguageOrder-v1\n";
    assert(!ApplyOrder(order+"rust-check\nrust-check",Kind::rust,ordered));
    assert(!ApplyOrder(order+"rust-check\npython-run",Kind::rust,ordered));
    assert(before == ordered);
    assert(ApplyOrder(order+"rust-release\nrust-run\nrust-doctor",Kind::rust,ordered));
    assert(ordered.size() == 18 && ordered[11] == before[11] && ordered.back() == before.back());
    assert(std::string(MenuActions[ordered[0]].id) == "rust-release");
    assert(std::string(MenuActions[ordered[1]].id) == "rust-run");
    assert(std::string(MenuActions[ordered[2]].id) == "rust-doctor");
    assert(ParseMenuState(header+"rust-run\npython-run",release,selected));
    ordered = VisibleActions(~0u,selected);
    assert(ApplyOrder(order+"rust-release\nrust-run",Kind::rust,ordered));
    assert(ordered.size() == 2 && std::string(MenuActions[ordered[0]].id) == "rust-run");
}
