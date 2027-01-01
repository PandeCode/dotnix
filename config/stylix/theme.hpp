// maps the palette onto dear imgui's style: square corners, one pixel borders,
// the accent only on what can be clicked or has focus.
//
//     ImGui::GetStyle() = theme::style(palette_dark);
//
// imgui has no colors for success or failure, so those come from the palette:
//
//     ImGui::PushStyleColor(ImGuiCol_Text, palette_dark.err);
#pragma once

#include "imgui.h"
#include "palette.hpp"

namespace theme {

inline ImVec4 color(ImU32 c, float alpha = 1.0f) {
    ImVec4 v = ImGui::ColorConvertU32ToFloat4(c);
    v.w = alpha;
    return v;
}

inline ImGuiStyle style(const Palette &p) {
    ImGuiStyle s;

    s.WindowRounding = 0;
    s.ChildRounding = 0;
    s.PopupRounding = 0;
    s.FrameRounding = 0;
    s.ScrollbarRounding = 0;
    s.GrabRounding = 0;
    s.ImageRounding = 0;
    s.TabRounding = 0;
    s.TreeLinesRounding = 0;
    s.MenuItemRounding = 0;
    s.SelectableRounding = 0;
    s.DragDropTargetRounding = 0;

    s.WindowBorderSize = 1;
    s.ChildBorderSize = 1;
    s.PopupBorderSize = 1;
    s.FrameBorderSize = 1;
    s.TabBorderSize = 0;
    s.TabBarOverlineSize = 2;

    const ImVec4 none = color(p.bg, 0);

    ImVec4 *c = s.Colors;
    c[ImGuiCol_Text] = color(p.text);
    c[ImGuiCol_TextDisabled] = color(p.muted);
    c[ImGuiCol_TextLink] = color(p.accent);
    c[ImGuiCol_TextSelectedBg] = color(p.accent, 0.3f);
    c[ImGuiCol_InputTextCursor] = color(p.accent);

    c[ImGuiCol_WindowBg] = color(p.bg);
    c[ImGuiCol_ChildBg] = none;
    c[ImGuiCol_PopupBg] = color(p.surface);
    c[ImGuiCol_MenuBarBg] = color(p.surface);
    c[ImGuiCol_TitleBg] = color(p.surface);
    c[ImGuiCol_TitleBgActive] = color(p.raised);
    c[ImGuiCol_TitleBgCollapsed] = color(p.surface);
    c[ImGuiCol_Border] = color(p.border);
    c[ImGuiCol_BorderShadow] = none;

    // text entries, sliders, checkboxes
    c[ImGuiCol_FrameBg] = color(p.surface);
    c[ImGuiCol_FrameBgHovered] = color(p.raised);
    c[ImGuiCol_FrameBgActive] = color(p.raised);
    c[ImGuiCol_CheckMark] = color(p.accent);
    c[ImGuiCol_CheckboxSelectedBg] = color(p.surface);
    c[ImGuiCol_SliderGrab] = color(p.accent);
    c[ImGuiCol_SliderGrabActive] = color(p.bright);

    c[ImGuiCol_Button] = color(p.raised);
    c[ImGuiCol_ButtonHovered] = color(p.border);
    c[ImGuiCol_ButtonActive] = color(p.bg);

    // selected rows, menu items, tree nodes
    c[ImGuiCol_Header] = color(p.raised);
    c[ImGuiCol_HeaderHovered] = color(p.border);
    c[ImGuiCol_HeaderActive] = color(p.border);

    c[ImGuiCol_Tab] = color(p.bg);
    c[ImGuiCol_TabHovered] = color(p.border);
    c[ImGuiCol_TabSelected] = color(p.raised);
    c[ImGuiCol_TabSelectedOverline] = color(p.accent);
    c[ImGuiCol_TabDimmed] = color(p.bg);
    c[ImGuiCol_TabDimmedSelected] = color(p.surface);
    c[ImGuiCol_TabDimmedSelectedOverline] = color(p.dim);
    c[ImGuiCol_UnsavedMarker] = color(p.warn);

    c[ImGuiCol_ScrollbarBg] = none;
    c[ImGuiCol_ScrollbarGrab] = color(p.border);
    c[ImGuiCol_ScrollbarGrabHovered] = color(p.dim);
    c[ImGuiCol_ScrollbarGrabActive] = color(p.muted);

    c[ImGuiCol_Separator] = color(p.border);
    c[ImGuiCol_SeparatorHovered] = color(p.accent);
    c[ImGuiCol_SeparatorActive] = color(p.accent);
    c[ImGuiCol_ResizeGrip] = color(p.border);
    c[ImGuiCol_ResizeGripHovered] = color(p.accent);
    c[ImGuiCol_ResizeGripActive] = color(p.accent);
    c[ImGuiCol_TreeLines] = color(p.border);

    c[ImGuiCol_TableHeaderBg] = color(p.surface);
    c[ImGuiCol_TableBorderStrong] = color(p.border);
    c[ImGuiCol_TableBorderLight] = color(p.raised);
    c[ImGuiCol_TableRowBg] = none;
    c[ImGuiCol_TableRowBgAlt] = color(p.surface);

    c[ImGuiCol_PlotLines] = color(p.string);
    c[ImGuiCol_PlotLinesHovered] = color(p.bright);
    c[ImGuiCol_PlotHistogram] = color(p.string);
    c[ImGuiCol_PlotHistogramHovered] = color(p.bright);

    c[ImGuiCol_DragDropTarget] = color(p.accent);
    c[ImGuiCol_DragDropTargetBg] = color(p.accent, 0.2f);
    c[ImGuiCol_NavCursor] = color(p.accent);
    c[ImGuiCol_NavWindowingHighlight] = color(p.accent);
    c[ImGuiCol_NavWindowingDimBg] = color(p.dim, 0.4f);
    c[ImGuiCol_ModalWindowDimBg] = color(p.dim, 0.4f);

    return s;
}

} // namespace theme
