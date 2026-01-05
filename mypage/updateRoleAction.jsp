<%@ page language="java" contentType="text/html; charset=UTF-8" pageEncoding="UTF-8"%>
<%@ page import="java.sql.*, java.util.*, javax.sql.*, javax.naming.*" %>

<%!
    // ===== JS 문자열 컨텍스트 이스케이프 (alert('...') 안전) =====
    private String escJs(String s) {
        if (s == null) return "";
        StringBuilder sb = new StringBuilder(s.length() + 16);
        for (int i = 0; i < s.length(); i++) {
            char c = s.charAt(i);
            switch (c) {
                case '\\': sb.append("\\\\"); break;
                case '\'': sb.append("\\'"); break;
                case '\"': sb.append("\\\""); break;
                case '\r': sb.append("\\r"); break;
                case '\n': sb.append("\\n"); break;
                case '\t': sb.append("\\t"); break;
                case '\b': sb.append("\\b"); break;
                case '\f': sb.append("\\f"); break;
                case '<': sb.append("\\x3C"); break; // </script> 방지에 도움
                case '>': sb.append("\\x3E"); break;
                case '&': sb.append("\\x26"); break;
                default: sb.append(c);
            }
        }
        return sb.toString();
    }

    // ===== 단순 Role 화이트리스트 =====
    private boolean isAllowedRole(String role) {
        if (role == null) return false;
        // 필요하면 여기만 늘리면 됨
        return "USER".equals(role) || "HCP".equals(role);
    }
%>

<%
    request.setCharacterEncoding("UTF-8");

    String targetId = request.getParameter("targetId");
    String newRole = request.getParameter("newRole");

    Map<String, String> currentUser = (Map<String, String>) session.getAttribute("sks_current_user");
    if (currentUser == null || !"ADMIN".equals(currentUser.get("role"))) {
        out.println("<script>alert('권한이 없습니다.'); location.href='../index.jsp';</script>");
        return;
    }

    if (targetId == null || targetId.trim().isEmpty() || newRole == null || newRole.trim().isEmpty()) {
        out.println("<script>alert('잘못된 접근입니다.'); history.back();</script>");
        return;
    }

    targetId = targetId.trim();
    newRole = newRole.trim();

    // ✅ Role 화이트리스트 검증 (ADMIN 부여 차단 포함)
    if ("ADMIN".equalsIgnoreCase(newRole) || !isAllowedRole(newRole)) {
        out.println("<script>alert('허용되지 않은 권한 값입니다.'); history.back();</script>");
        return;
    }

    // (선택) targetId 형식 제한: 아이디 정책이 있다면 맞춰서 제한
    // 예: 소문자+숫자 4~20
    if (!targetId.matches("^(?=.*[a-z])(?=.*\\d)[a-z0-9]{4,20}$")) {
        out.println("<script>alert('잘못된 사용자 ID 형식입니다.'); history.back();</script>");
        return;
    }

    try {
        InitialContext ic = new InitialContext();
        DataSource ds = (DataSource) ic.lookup("java:comp/env/jdbc/HospitalDB");

        try (Connection conn = ds.getConnection();
             PreparedStatement pstmt = conn.prepareStatement("UPDATE users SET role = ? WHERE id = ?")) {

            pstmt.setString(1, newRole);
            pstmt.setString(2, targetId);

            int result = pstmt.executeUpdate();

            if (result > 0) {
                String msg = targetId + "님의 권한이 " + newRole + "(으)로 변경되었습니다.";
                out.println("<script>alert('" + escJs(msg) + "'); location.href='userRoleList.jsp';</script>");
            } else {
                out.println("<script>alert('변경에 실패했습니다. 해당 사용자가 존재하지 않을 수 있습니다.'); history.back();</script>");
            }
        }

    } catch (Exception e) {
        // ✅ 사용자에게 내부 에러메시지 노출 금지 (서버 로그만)
        getServletContext().log("[updateRoleAction.jsp] DB error", e);
        out.println("<script>alert('서버 오류가 발생했습니다.'); history.back();</script>");
    }
%>

