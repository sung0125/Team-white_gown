<%@ page language="java" contentType="text/html; charset=UTF-8" pageEncoding="UTF-8"%>
<%@ page import="java.sql.*, java.util.*" %>
<%@ page import="javax.naming.*" %>
<%@ page import="javax.sql.*" %>

<%
    request.setCharacterEncoding("UTF-8");
    String cp = request.getContextPath();

    Object userObj = session.getAttribute("sks_current_user");
    if (userObj == null || !(userObj instanceof Map)) {
        response.sendRedirect(cp + "/login/login.jsp");
        return;
    }

    Map<String, Object> userMap = (Map<String, Object>) userObj;
    String sessionId = String.valueOf(userMap.get("id"));
    if (sessionId == null || sessionId.equals("null") || sessionId.trim().isEmpty()) {
        response.sendRedirect(cp + "/login/login.jsp");
        return;
    }

    DataSource ds = null;
    try {
        ds = (DataSource) new InitialContext().lookup("java:comp/env/jdbc/HospitalDB");
    } catch (Exception e) {
        getServletContext().log("[deleteAccountAction.jsp] JNDI lookup error", e);
    }

    if (ds == null) {
        out.println("<script>alert('서버 설정 오류가 발생했습니다.'); location.href='" + cp + "/mypage/mypage.jsp';</script>");
        return;
    }

    try (Connection conn = ds.getConnection()) {
        String sql = "DELETE FROM users WHERE id = ?";
        try (PreparedStatement pstmt = conn.prepareStatement(sql)) {
            pstmt.setString(1, sessionId);
            int rows = pstmt.executeUpdate();
            if (rows > 0) {
                session.invalidate();
                out.println("<script>alert('탈퇴가 완료되었습니다.'); location.href='" + cp + "/index.jsp';</script>");
            } else {
                out.println("<script>alert('탈퇴 처리에 실패했습니다.'); history.back();</script>");
            }
        }
    } catch (Exception e) {
        getServletContext().log("[deleteAccountAction.jsp] DB error", e);
        out.println("<script>alert('서버 오류가 발생했습니다.'); history.back();</script>");
    }
%>

