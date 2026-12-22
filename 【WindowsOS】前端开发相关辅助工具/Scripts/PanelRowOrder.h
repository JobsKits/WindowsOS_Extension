// PanelRowOrder.h | Jobs Explorer
// Created by Jobs on 2026年12月21日，星期一.
// 安装清单仍是权限来源，排序文件只决定已选动作的显示顺序。
#pragma once
#include <algorithm>
#include <map>
#include <string>

namespace JobsPanelOrder {
using Order = std::map<std::string, size_t>;
constexpr size_t MaxSize = 16384;

inline Order Parse(const std::string& text) {
    const std::string header = "JobsPanelOrder-v1\n";
    if (text.size() > MaxSize || text.compare(0, header.size(), header) != 0) return {};
    Order order;
    size_t offset = header.size();
    for (;;) {
        const auto end = text.find('\n', offset);
        const auto id = text.substr(offset, end - offset);
        if (id.empty() || id.front() < 'a' || id.front() > 'z' ||
            id.find_first_not_of("abcdefghijklmnopqrstuvwxyz0123456789-") != std::string::npos ||
            !order.emplace(id, order.size()).second) return {};
        if (end == std::string::npos) break;
        offset = end + 1;
    }
    return order;
}

inline size_t Rank(const Order& order, const std::string& id) {
    const auto entry = order.find(id);
    return entry == order.end() ? order.size() : entry->second;
}

#if defined(_WIN32) && defined(_WINDOWS_)
inline Order Load() {
    wchar_t base[MAX_PATH]{};
    if (FAILED(SHGetFolderPathW(nullptr, CSIDL_LOCAL_APPDATA, nullptr, SHGFP_TYPE_CURRENT, base))) return {};
    const auto path = std::wstring(base) + L"\\Jobs\\WindowsExtension\\panel-row-order.txt";
    const auto file = CreateFileW(path.c_str(), GENERIC_READ, FILE_SHARE_READ | FILE_SHARE_DELETE,
                                  nullptr, OPEN_EXISTING, FILE_FLAG_OPEN_REPARSE_POINT, nullptr);
    if (file == INVALID_HANDLE_VALUE) return {};
    BY_HANDLE_FILE_INFORMATION info{};
    DWORD bytes = 0;
    char data[MaxSize];
    const bool valid = GetFileInformationByHandle(file, &info) &&
        !(info.dwFileAttributes & (FILE_ATTRIBUTE_DIRECTORY | FILE_ATTRIBUTE_REPARSE_POINT)) &&
        !info.nFileSizeHigh && info.nFileSizeLow <= sizeof(data) &&
        ReadFile(file, data, info.nFileSizeLow, &bytes, nullptr) && bytes == info.nFileSizeLow;
    CloseHandle(file);
    return valid ? Parse(std::string(data, bytes)) : Order{};
}
#endif
}
