// shlobj.h | desktop menu isolated boundary
// Created by Jobs on 2026年11月18日，星期三.
#pragma once
#include "windows.h"
#include "../../../【WindowsOS】磁盘剩余空间/Tests/ContextMenuFreshnessTests.cpp/Win32Stubs/shlobj.h"
static const GUID FOLDERID_Desktop = {4, 0, 0, {0}};
BOOL ILIsEmpty(PCIDLIST_ABSOLUTE);
HRESULT SHGetKnownFolderPath(REFIID, DWORD, HANDLE, PWSTR*);
BOOL SHGetPathFromIDListEx(PCIDLIST_ABSOLUTE, wchar_t*, DWORD, UINT);
void CoTaskMemFree(void*);


constexpr UINT SIGDN_FILESYSPATH = 1;
#define IID_PPV_ARGS(items) IID_IUnknown, reinterpret_cast<void**>(items)
struct IShellItem {
    HRESULT GetDisplayName(UINT, PWSTR*);
    void Release() {}
};
struct IShellItemArray {
    HRESULT GetCount(DWORD*);
    HRESULT GetItemAt(DWORD, IShellItem**);
    void Release() {}
};
HRESULT SHCreateShellItemArrayFromDataObject(IDataObject*, REFIID, void**);
