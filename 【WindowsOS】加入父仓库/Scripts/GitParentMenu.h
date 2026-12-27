// GitParentMenu.h | JobsGitParent
// Created by Jobs on 2026年12月24日，星期四.
#pragma once
#include <string>

namespace JobsGitParent {
// 与提交回退处理器共用原生父菜单。两包可能以任意顺序收到 Explorer 回调。
// 相邻处理器的加载顺序由 Explorer 决定，故按已显示子项排序。
inline int GitOrder(const std::wstring& text) {
    if (text.find(L"⬇") == 0) return 0;
    if (text.find(L"➕") == 0) return 1;
    if (text.find(L"📝") == 0) return 2;
    if (text.find(L"🚀") == 0) return 3;
    if (text.find(L"📤") == 0) return 4;
    if (text.find(L"⏫") == 0) return 5;
    if (text.find(L"🪆") == 0) return 6;
    return 7;
}
inline bool InsertParent(HMENU root, UINT position, UINT command, const std::wstring& title) {
    constexpr auto groupTitle = L"🌿 Git操作";
    const int count = GetMenuItemCount(root);
    if (count < 0) return false;
    HMENU group = nullptr;
    for (int index = 0; index < count; ++index) {
        wchar_t caption[128] = {};
        MENUITEMINFOW item = {};
        item.cbSize = sizeof(item);
        item.fMask = MIIM_STRING | MIIM_SUBMENU;
        item.dwTypeData = caption;
        item.cch = 128;
        if (!GetMenuItemInfoW(root, index, TRUE, &item)) return false;
        if (item.hSubMenu && std::wstring(caption) == groupTitle) {
            group = item.hSubMenu;
            break;
        }
    }
    UINT insertAt = 0;
    const bool created = !group;
    if (created) {
        group = CreatePopupMenu();
        if (!group) return false;
    } else {
        const int children = GetMenuItemCount(group);
        if (children < 0) return false;
        for (int index = 0; index < children; ++index) {
            wchar_t caption[128] = {};
            MENUITEMINFOW item = {};
            item.cbSize = sizeof(item);
            item.fMask = MIIM_STRING;
            item.dwTypeData = caption;
            item.cch = 128;
            if (!GetMenuItemInfoW(group, index, TRUE, &item) || GitOrder(caption) == GitOrder(title)) return false;
            if (GitOrder(caption) < GitOrder(title)) insertAt = static_cast<UINT>(index + 1);
        }
    }
    if (!InsertMenuW(group, insertAt, MF_BYPOSITION | MF_STRING, command, title.c_str()) ||
        (created && !InsertMenuW(root, position, MF_BYPOSITION | MF_POPUP,
                                 reinterpret_cast<UINT_PTR>(group), groupTitle))) {
        if (created) DestroyMenu(group);
        return false;
    }
    return true;
}
}
