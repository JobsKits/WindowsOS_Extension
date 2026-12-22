// SimulatorProject.h | Jobs Windows simulator menus
// Created by Jobs on 2026年12月20日，星期日.
#pragma once
#include "FrontendProject.h"
#include "DesktopMenuOrder.h"

namespace JobsSimulator {
inline std::wstring SelectedPath(IDataObject* selection) {
    IShellItemArray* items = nullptr;
    if (FAILED(SHCreateShellItemArrayFromDataObject(selection, IID_PPV_ARGS(&items)))) return {};
    DWORD count = 0;
    IShellItem* item = nullptr;
    const bool single = SUCCEEDED(items->GetCount(&count)) && count == 1 &&
        SUCCEEDED(items->GetItemAt(0, &item));
    items->Release();
    if (!single || !item) return {};
    PWSTR path = nullptr;
    const HRESULT result = item->GetDisplayName(SIGDN_FILESYSPATH, &path);
    item->Release();
    if (FAILED(result) || !path) return {};
    std::wstring selected(path);
    CoTaskMemFree(path);
    return selected;
}

// 与前端辅助工具使用相同的本地文件读取边界，菜单不加载项目脚本。
inline int PathKind(const std::wstring& path) {
    const DWORD flags = GetFileAttributesW(path.c_str());
    if (flags == INVALID_FILE_ATTRIBUTES) {
        const DWORD error = GetLastError();
        return error == ERROR_FILE_NOT_FOUND || error == ERROR_PATH_NOT_FOUND ? -1 : 2;
    }
    if (flags & FILE_ATTRIBUTE_REPARSE_POINT) return 2;
    const size_t rootBoundary = 3;
    std::wstring parent = path;
    while (parent.size() > rootBoundary) {
        const auto slash = parent.find_last_of(L"\\/");
        if (slash == std::wstring::npos || slash < rootBoundary) break;
        parent.resize(slash);
        const DWORD attributes = GetFileAttributesW(parent.c_str());
        if (attributes == INVALID_FILE_ATTRIBUTES || (attributes & FILE_ATTRIBUTE_REPARSE_POINT)) return 2;
    }
    return (flags & FILE_ATTRIBUTE_DIRECTORY) ? 1 : 0;
}
inline bool Entries(const std::wstring& path, std::vector<std::wstring>& entries) {
    if (PathKind(path) != 1) return false;
    WIN32_FIND_DATAW data;
    const std::wstring pattern = path + L"\\*";
    HANDLE find = FindFirstFileW(pattern.c_str(), &data);
    if (find == INVALID_HANDLE_VALUE) return GetLastError() == ERROR_FILE_NOT_FOUND;
    do {
        const std::wstring name(data.cFileName);
        if (name == L"." || name == L"..") continue;
        entries.push_back(name);
        if (entries.size() >= 1024) {
            FindClose(find);
            return true;
        }
    } while (FindNextFileW(find, &data));
    const bool okay = GetLastError() == ERROR_NO_MORE_FILES;
    FindClose(find);
    return okay;
}
inline bool ReadMetadata(const std::wstring& path, std::string& output) {
    if (PathKind(path) != 0) return false;
    HANDLE handle = CreateFileW(path.c_str(), GENERIC_READ, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE,
        nullptr, OPEN_EXISTING, FILE_FLAG_OPEN_REPARSE_POINT, nullptr);
    if (handle == INVALID_HANDLE_VALUE) return false;
    BY_HANDLE_FILE_INFORMATION info = {};
    DWORD length = 0;
    const bool bounded = GetFileInformationByHandle(handle, &info) &&
        !(info.dwFileAttributes & (FILE_ATTRIBUTE_DIRECTORY | FILE_ATTRIBUTE_REPARSE_POINT)) &&
        !info.nFileSizeHigh && info.nFileSizeLow <= 1024 * 1024;
    if (bounded) output.resize(info.nFileSizeLow);
    const bool result = bounded && (output.empty() || ReadFile(handle, &output[0], info.nFileSizeLow, &length, nullptr))
        && length == info.nFileSizeLow;
    CloseHandle(handle);
    return result;
}

inline bool Matches(const std::wstring& path, JobsFrontend::Kind platform) {
    if (path.size() < 3 || path[1] != L':' || path[2] != L'\\' || PathIsUNCW(path.c_str())) return false;
    const wchar_t drive[] = {path[0], L':', L'\\', 0};
    const UINT type = GetDriveTypeW(drive);
    if ((type != DRIVE_FIXED && type != DRIVE_REMOVABLE) || PathKind(path) != 1) return false;
    std::string metadata;
    if (ReadMetadata(JobsFrontend::Join(path, L"pubspec.yaml"), metadata) &&
        JobsFlutter::IsFlutterPubspec(metadata)) return true;
    // 普通目录在这里结束，避免四个独立处理器重复探测 Web 框架或枚举模块。
    const auto has = [&](const wchar_t* marker) {
        return PathKind(JobsFrontend::Join(path, marker)) == 0;
    };
    if (platform == JobsFrontend::Kind::Harmony) {
        if (!has(L"build-profile.json5") || !has(L"oh-package.json5")) return false;
    } else if (!has(L"settings.gradle") && !has(L"settings.gradle.kts") &&
               !has(L"build.gradle") && !has(L"build.gradle.kts")) return false;
    return JobsFrontend::Detect({PathKind, Entries, ReadMetadata}, path) == platform;
}

// 桌面按操作分组，项目按平台分组。两种场景互斥，复用相同的排序标记。
inline JobsDesktopMenuOrder::Rank ProjectRank(JobsDesktopMenuOrder::Rank action) {
    using JobsDesktopMenuOrder::Rank;
    if (action == Rank::RepairAndroid) return Rank::CreateHarmony;
    if (action == Rank::CreateHarmony) return Rank::RepairAndroid;
    return action;
}
}
