// GitPusherMenuTests.cpp | portable metadata gate tests
// Created by Jobs on 2026年12月21日，星期一.
#include "../../【WindowsOS】仅push/Scripts/GitPushTarget.h"
#include <map>
#include <iostream>
#include <stdexcept>

// 用内存菜单验证实际分组逻辑，不注册扩展或创建系统窗口。
namespace {
struct FakeMenu;
using HMENU = FakeMenu*;
using UINT = unsigned;
using UINT_PTR = std::uintptr_t;
constexpr UINT TRUE = 1, MIIM_STRING = 1, MIIM_SUBMENU = 2, MF_BYPOSITION = 4, MF_STRING = 8, MF_POPUP = 16;
struct MENUITEMINFOW { UINT cbSize, fMask; wchar_t* dwTypeData; UINT cch; HMENU hSubMenu; };
struct Row { std::wstring text; HMENU group; UINT_PTR command; };
struct FakeMenu { std::vector<Row> rows; };
static int GetMenuItemCount(HMENU menu) { return static_cast<int>(menu->rows.size()); }
static bool GetMenuItemInfoW(HMENU menu, int index, UINT, MENUITEMINFOW* item) {
    const auto& row = menu->rows.at(index);
    if (row.text.size() >= item->cch) return false;
    row.text.copy(item->dwTypeData, row.text.size());
    item->hSubMenu = row.group;
    return true;
}
static HMENU CreatePopupMenu() { return new FakeMenu; }
static void DestroyMenu(HMENU menu) { delete menu; }
static bool InsertMenuW(HMENU menu, UINT index, UINT flags, UINT_PTR value, const wchar_t* caption) {
    if (index > menu->rows.size()) return false;
    menu->rows.insert(menu->rows.begin() + index, {caption, flags & MF_POPUP ? reinterpret_cast<HMENU>(value) : nullptr, value});
    return true;
}
}

#include "../../【WindowsOS】仅push/Scripts/GitPushMenu.h"

static int CheckGitGroup() {
    using JobsGitPusher::InsertPush;
    const std::wstring title = L"⏫ 仅push";
    FakeMenu root;
    if (!InsertPush(&root, 0, 71, title) || root.rows.size() != 1 || root.rows[0].text != L"🌿 Git操作")
        throw std::runtime_error("one Git parent");
    HMENU group = root.rows.at(0).group;
    if (!group || group->rows.at(0).text != title || group->rows.at(0).command != 71)
        throw std::runtime_error("push inside parent");
    if (InsertPush(&root, 0, 72, title) || group->rows.size() != 1)
        throw std::runtime_error("duplicate push");
    group->rows = {{L"⏪ Git 提交回退", nullptr, 81}};
    if (!InsertPush(&root, 0, 73, title) || root.rows.size() != 1 || group->rows.at(0).text != title ||
        group->rows.at(1).command != 81) throw std::runtime_error("reuse rollback group");
    group->rows = {{L"⬇️ 拉取 Git 到最新", nullptr, 80}, {L"⏪ Git 提交回退", nullptr, 81}};
    if (!InsertPush(&root, 0, 74, title) || root.rows.size() != 1 || group->rows.at(1).text != title ||
        group->rows.at(0).command != 80 || group->rows.at(2).command != 81)
        throw std::runtime_error("push directly follows pull");
    DestroyMenu(group);
    return 5;
}

struct Fixture {
    std::map<std::wstring,int> types;
    std::map<std::wstring,std::wstring> content;
    int assertions = 0;
    static std::wstring Absolute(const std::wstring& path) {
        std::vector<std::wstring> parts;
        std::wstring piece;
        for (size_t i = 0; i <= path.size(); ++i) {
            const auto c = i == path.size() ? L'\\' : path[i];
            if (c != L'\\' && c != L'/') { piece += c; continue; }
            if (piece == L"..") { if (parts.size() <= 1) return L""; parts.pop_back(); }
            else if (!piece.empty() && piece != L".") parts.push_back(piece);
            piece.clear();
        }
        std::wstring result;
        for (const auto& part : parts) result += (result.empty() ? L"" : L"\\") + part;
        if (result.size() == 2) result += L"\\";
        return result;
    }
    void File(const std::wstring& path, const std::wstring& data) { types[path] = 0; content[path] = data; }
    void Directory(const std::wstring& path) { types[path] = 1; }
    void Metadata(const std::wstring& metadata) {
        Directory(metadata); Directory(metadata + L"\\objects"); Directory(metadata + L"\\refs");
        File(metadata + L"\\config", L"[core]"); File(metadata + L"\\HEAD", L"ref: refs/heads/main\n");
    }
    void Repository(const std::wstring& root) {
        Directory(root);
        Metadata(root + L"\\.git");
    }
    JobsGit::Files Files() {
        return {
            [this](const std::wstring& path) { auto at=types.find(path); return at==types.end() ? -1 : at->second; },
            [this](const std::wstring& path,std::wstring& value) { auto at=content.find(path); if(at==content.end())return false;value=at->second;return true; },
            Absolute
        };
    }
    void Check(const std::wstring& path,bool expected,const char* label) {
        ++assertions;
        if (JobsGit::WorkingTreeRoot(Files(),path) != expected) throw std::runtime_error(label);
    }
};
int main() {
    Fixture f;
    f.assertions += CheckGitGroup();
    f.Directory(L"C:\\"); f.Directory(L"C:\\ordinary");
    f.Check(L"C:\\ordinary",false,"ordinary hidden");
    f.Repository(L"C:\\repo");
    f.Check(L"C:\\repo",true,"root shown");
    f.Directory(L"C:\\repo\\src");
    f.Check(L"C:\\repo\\src",false,"internal directory hidden");
    f.Directory(L"C:\\repo\\module");
    f.Metadata(L"C:\\repo\\.git\\modules\\module");
    f.File(L"C:\\repo\\module\\.git", L"gitdir: ../.git/modules/module\n");
    f.Check(L"C:\\repo\\module",true,"submodule root inside parent repository");
    f.Directory(L"C:\\repo\\module\\child");
    f.Check(L"C:\\repo\\module\\child",false,"submodule child must not inherit either repository");
    f.File(L"C:\\repo\\module\\.git", L"gitdir: ../.git/modules/missing\n");
    f.Check(L"C:\\repo\\module",false,"broken submodule does not fall back to parent");
    f.Check(L"C:\\repo\\.git",false,"metadata hidden");
    f.Check(L"C:\\repo\\.git\\objects",false,"metadata internals hidden");
    f.File(L"C:\\repo\\src\\.git",L"malformed");
    f.Check(L"C:\\repo\\src",false,"malformed inner gitfile blocks parent");
    f.types.erase(L"C:\\repo\\src\\.git");
    f.Repository(L"C:\\repo\\src");
    f.Check(L"C:\\repo\\src",true,"independent inner repository shown");
    f.File(L"C:\\repo\\src\\.git\\HEAD",L"invalid");
    f.Check(L"C:\\repo\\src",false,"malformed inner gitdir blocks parent");
    f.types[L"C:\\repo\\src\\.git"] = 2;
    f.Check(L"C:\\repo\\src",false,"symlink gitdir hidden");
    f.Repository(L"C:\\repo\\.GiT\\hidden");
    f.Check(L"C:\\repo\\.GiT\\hidden",false,"metadata subtree rejected");
    f.Directory(L"C:\\fake"); f.Directory(L"C:\\fake\\.git");
    f.Check(L"C:\\fake",false,"empty marker hidden");
    auto probe = [](const std::wstring& path) { return JobsGitPusher::Target{path, 1, 42}; };
    const auto shown = JobsGitPusher::Candidate(L"C:\\repo", probe, f.Files());
    if (!shown.Matches(JobsGitPusher::Candidate(L"C:\\repo", probe, f.Files()))) throw std::runtime_error("unchanged root");
    f.types.erase(L"C:\\repo\\.git");
    if (shown.Matches(JobsGitPusher::Candidate(L"C:\\repo", probe, f.Files()))) throw std::runtime_error("stale menu");
    f.Repository(L"C:\\repo");
    f.assertions += 2;
    f.Directory(L"C:\\sub");
    f.File(L"C:\\sub\\.git",L"gitdir: ../repo/.git\n");
    f.Check(L"C:\\sub",true,"relative gitfile shown");
    f.File(L"C:\\sub\\.git",L"gitdir: C:repo");
    f.Check(L"C:\\sub",false,"drive-relative gitfile rejected");
    f.File(L"C:\\sub\\.git",L"gitdir: \\\\server\\repo");
    f.Check(L"C:\\sub",false,"UNC gitfile rejected");
    f.File(L"C:\\sub\\.git",L"gitdir: /repo");
    f.Check(L"C:\\sub",false,"rooted drive-ambiguous gitfile rejected");
    f.Directory(L"C:\\worktree");
    f.Directory(L"C:\\repo\\.git\\worktrees\\a");
    f.File(L"C:\\repo\\.git\\worktrees\\a\\HEAD",L"ref: refs/heads/linked");
    f.File(L"C:\\repo\\.git\\worktrees\\a\\commondir",L"../..");
    f.File(L"C:\\worktree\\.git",L"gitdir: C:\\repo\\.git\\worktrees\\a");
    f.Check(L"C:\\worktree",true,"worktree commondir shown");
    f.File(L"C:\\repo\\.git\\worktrees\\a\\commondir",L"../../missing");
    f.Check(L"C:\\worktree",false,"missing common hidden");
    f.File(L"C:\\repo\\.git\\HEAD",std::wstring(40,L'a'));
    f.Check(L"C:\\repo",true,"detached metadata valid but execution checks branch");
    f.File(L"C:\\repo\\.git\\HEAD",L"ref: refs/heads/../main");
    f.Check(L"C:\\repo",false,"malformed HEAD hidden");
    f.File(L"C:\\repo\\.git\\HEAD",L"ref: refs/heads/main\nextra");
    f.Check(L"C:\\repo",false,"multiline HEAD hidden");
    f.Repository(L"C:\\reftable");
    f.types.erase(L"C:\\reftable\\.git\\refs");
    f.Directory(L"C:\\reftable\\.git\\reftable");
    f.Check(L"C:\\reftable",true,"reftable reference storage shown");
    f.types[L"C:\\repo"] = 2;
    f.Check(L"C:\\repo",false,"nonordinary target hidden");
    f.File(L"C:\\file",L"x"); f.Check(L"C:\\file",false,"file target hidden");
    f.Check(L"",false,"empty hidden");
    std::cout << "PASS GitPusherMenuTests: " << f.assertions << " assertions\n";
}
