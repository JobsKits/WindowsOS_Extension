// ShortcutTarget.h | WindowsOS@Extension
// Created by Jobs on 2026年11月24日，星期二.
#pragma once

#include <algorithm>
#include <cwctype>
#include <string>
#include <utility>
#include <vector>

#ifdef _WIN32
#include <windows.h>
#include <shlobj.h>
#endif

namespace JobsShortcutTarget {
    constexpr size_t MaximumHops = 32;

    inline bool SamePath(const std::wstring& left, const std::wstring& right) {
#ifdef _WIN32
        return CompareStringOrdinal(left.c_str(), -1, right.c_str(), -1, TRUE) == CSTR_EQUAL;
#else
        return left.size() == right.size() && std::equal(left.begin(), left.end(), right.begin(),
            [](wchar_t a, wchar_t b) { return std::towupper(a) == std::towupper(b); });
#endif
    }

    inline bool HasShortcutExtension(const std::wstring& path) {
        return path.size() >= 4 && SamePath(path.substr(path.size() - 4), L".lnk");
    }

    template <typename DirectoryCheck, typename ReadTarget>
    bool ResolveWith(std::wstring& path, DirectoryCheck isDirectory, ReadTarget readTarget) {
        std::vector<std::wstring> visited;
        while (HasShortcutExtension(path) && !isDirectory(path)) {
            if (visited.size() == MaximumHops || std::any_of(visited.begin(), visited.end(),
                [&](const std::wstring& entry) { return SamePath(entry, path); })) {
                path.clear();
                return false;
            }
            visited.push_back(path);
            path = readTarget(path);
        }
        return !path.empty();
    }

#ifdef _WIN32
    template <typename Interface>
    struct ComPointer {
        Interface* value = nullptr;
        ~ComPointer() { if (value) value->Release(); }
    };

    inline bool HasDriveRoot(const std::wstring& path, size_t offset = 0) {
        if (path.size() < offset + 3) return false;
        const wchar_t letter = std::towupper(path[offset]);
        return letter >= L'A' && letter <= L'Z' && path[offset + 1] == L':' && path[offset + 2] == L'\\';
    }

    inline bool IsAbsoluteFilePath(const std::wstring& path) {
        if (HasDriveRoot(path)) return true;
        if (path.compare(0, 4, L"\\\\?\\") == 0) {
            return HasDriveRoot(path, 4) || (path.size() > 8 && SamePath(path.substr(4, 4), L"UNC\\"));
        }
        return path.size() > 2 && path.compare(0, 2, L"\\\\") == 0 && path.compare(0, 4, L"\\\\.\\") != 0;
    }

    inline DWORD FileAttributes(const std::wstring& path) {
        if (path.size() < MAX_PATH || path.compare(0, 4, L"\\\\?\\") == 0) return GetFileAttributesW(path.c_str());
        if (HasDriveRoot(path)) return GetFileAttributesW((L"\\\\?\\" + path).c_str());
        if (path.compare(0, 2, L"\\\\") == 0) return GetFileAttributesW((L"\\\\?\\UNC\\" + path.substr(2)).c_str());
        return INVALID_FILE_ATTRIBUTES;
    }

    inline bool IsDirectory(const std::wstring& path) {
        const DWORD attributes = FileAttributes(path);
        return attributes != INVALID_FILE_ATTRIBUTES && (attributes & FILE_ATTRIBUTE_DIRECTORY) != 0;
    }

    inline bool IsExistingTarget(const std::wstring& path) {
        return IsAbsoluteFilePath(path) && FileAttributes(path) != INVALID_FILE_ATTRIBUTES;
    }

    inline std::wstring ReadTarget(const std::wstring& path) {
        if (!IsAbsoluteFilePath(path)) return {};
        const DWORD attributes = FileAttributes(path);
        if (attributes == INVALID_FILE_ATTRIBUTES || (attributes & FILE_ATTRIBUTE_REPARSE_POINT) != 0) return {};
        ComPointer<IShellLinkW> link;
        if (FAILED(CoCreateInstance(CLSID_ShellLink, nullptr, CLSCTX_INPROC_SERVER, IID_PPV_ARGS(&link.value)))) return {};
        ComPointer<IPersistFile> file;
        if (FAILED(link.value->QueryInterface(IID_PPV_ARGS(&file.value))) || FAILED(file.value->Load(path.c_str(), STGM_READ))) return {};

        // Shell PIDLs preserve the full path. Reading a link never saves it or invokes its command.
        struct TargetIdList {
            PIDLIST_ABSOLUTE value = nullptr;
            ~TargetIdList() { CoTaskMemFree(value); }
        } id;
        if (link.value->GetIDList(&id.value) == S_OK && id.value) {
            std::vector<wchar_t> buffer(32768);
            if (SHGetPathFromIDListEx(id.value, buffer.data(), static_cast<DWORD>(buffer.size()), GPFIDL_DEFAULT)) {
                std::wstring target(buffer.data());
                if (IsExistingTarget(target)) return target;
            }
        }

        // Some links carry only a stored path. Reject a possibly truncated GetPath result.
        wchar_t buffer[MAX_PATH] = {};
        if (link.value->GetPath(buffer, MAX_PATH, nullptr, 0) != S_OK) return {};
        std::wstring target(buffer);
        return target.size() < MAX_PATH - 1 && IsExistingTarget(target) ? std::move(target) : std::wstring();
    }
#endif

    inline bool Resolve(std::wstring& path) noexcept {
        try {
#ifdef _WIN32
            return ResolveWith(path, IsDirectory, ReadTarget);
#else
            // Non-Windows menu probes have no Shell COM host.
            return ResolveWith(path, [](const std::wstring&) { return false; },
                [](const std::wstring&) { return std::wstring(); });
#endif
        } catch (...) {
            path.clear();
            return false;
        }
    }
}
