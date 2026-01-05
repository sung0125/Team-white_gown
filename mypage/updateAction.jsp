<%@ page language="java" contentType="text/html; charset=UTF-8" pageEncoding="UTF-8"%>
<%@ page import="java.sql.*, java.util.*" %>
<%@ page import="javax.naming.*" %>
<%@ page import="javax.sql.*" %>
<%@ page import="org.mindrot.jbcrypt.BCrypt" %>

<%!
    // JS 문자열 컨텍스트 이스케이프
    private static String escJs(String s) {
        if (s == null) return "";
        StringBuilder sb = new StringBuilder(s.length() + 16);
        for (int i = 0; i < s.length(); i++) {
            char c = s.charAt(i);
            switch (c) {
                case '\\': sb.append("\\\\"); break;
                case '\'': sb.append("\\'"); break;
                case '"': sb.append("\\\""); break;
                case '\r': break;
                case '\n': sb.append("\\n"); break;
                case '\t': sb.append("\\t"); break;
                case '\b': sb.append("\\b"); break;
                case '\f': sb.append("\\f"); break;
                case '<': sb.append("\\x3C"); break;
                case '>': sb.append("\\x3E"); break;
                case '&': sb.append("\\x26"); break;
                default: sb.append(c);
            }
        }
        return sb.toString();
    }

    private static String safe(String s) { return (s == null) ? "" : s.trim(); }
%>

<%
    request.setCharacterEncoding("UTF-8");
    String cp = request.getContextPath();

    // ===== 세션 체크 =====
    Object userObj = session.getAttribute("sks_current_user");
    if (userObj == null || !(userObj instanceof Map)) {
        response.sendRedirect(cp + "/login/login.jsp");
        return;
    }
    Map<String, Object> userMap = (Map<String, Object>) userObj;

    String sessionId = String.valueOf(userMap.get("id"));
    if (sessionId == null || "null".equals(sessionId) || sessionId.trim().isEmpty()) {
        response.sendRedirect(cp + "/login/login.jsp");
        return;
    }

    // ===== mode 분기 =====
    String mode = safe(request.getParameter("mode"));
    if (mode.isEmpty()) mode = "info"; // 기본값

    // ===== JNDI DataSource =====
    DataSource ds = null;
    try {
        ds = (DataSource) new InitialContext().lookup("java:comp/env/jdbc/HospitalDB");
    } catch (Exception e) {
        getServletContext().log("[updateAction.jsp] JNDI lookup error", e);
    }

    if (ds == null) {
        out.println("<script>alert('서버 설정 오류가 발생했습니다.'); location.href='" + escJs(cp) + "/mypage/editInfo.jsp';</script>");
        return;
    }

    // ===== mode=password: 비밀번호 변경 =====
    if ("password".equalsIgnoreCase(mode)) {

        String currentPwd = request.getParameter("current_pwd");
        String newPwd = request.getParameter("new_pwd");

        if (currentPwd == null || newPwd == null || safe(currentPwd).isEmpty() || safe(newPwd).isEmpty()) {
            out.println("<script>alert('필수 항목을 입력해 주세요.'); location.href='" + escJs(cp) + "/mypage/editInfo.jsp?err=필수%20항목을%20입력해%20주세요.';</script>");
            return;
        }

        // (선택) 최소 길이만 간단히 체크 - 필요하면 너 규칙에 맞게 강화 가능
        if (newPwd.length() < 8) {
            out.println("<script>alert('새 비밀번호는 8자 이상으로 설정해 주세요.'); location.href='" + escJs(cp) + "/mypage/editInfo.jsp?err=새%20비밀번호는%208자%20이상으로%20설정해%20주세요.';</script>");
            return;
        }

        try (Connection conn = ds.getConnection()) {

            // 1) 현재 해시 조회
            String dbHash = null;
            String sel = "SELECT pwd FROM users WHERE id=?";
            try (PreparedStatement ps = conn.prepareStatement(sel)) {
                ps.setString(1, sessionId);
                try (ResultSet rs = ps.executeQuery()) {
                    if (rs.next()) dbHash = rs.getString("pwd");
                }
            }

            if (dbHash == null || dbHash.trim().isEmpty()) {
                out.println("<script>alert('계정 정보를 확인할 수 없습니다.'); location.href='" + escJs(cp) + "/mypage/editInfo.jsp?err=계정%20정보를%20확인할%20수%20없습니다.';</script>");
                return;
            }

            // 2) 현재 비밀번호 검증(BCrypt)
            boolean ok = false;
            try {
                ok = BCrypt.checkpw(currentPwd, dbHash);
            } catch (Exception ex) {
                // 해시 형식이 아니거나 예외
                getServletContext().log("[updateAction.jsp] BCrypt checkpw error", ex);
                ok = false;
            }

            if (!ok) {
                out.println("<script>alert('현재 비밀번호가 일치하지 않습니다.'); location.href='" + escJs(cp) + "/mypage/editInfo.jsp?err=현재%20비밀번호가%20일치하지%20않습니다.';</script>");
                return;
            }

            // 3) 새 비밀번호 해시 저장
            String newHash = BCrypt.hashpw(newPwd, BCrypt.gensalt(12));

            // fail_count/last_fail_time 컬럼이 있다면 같이 초기화(없으면 SQL만 바꿔주면 됨)
            // 아래는 컬럼이 있을 때도 안전하게 동작하도록 try/catch로 분리
            boolean updated = false;

            String upd1 = "UPDATE users SET pwd=? WHERE id=?";
            try (PreparedStatement ps = conn.prepareStatement(upd1)) {
                ps.setString(1, newHash);
                ps.setString(2, sessionId);
                updated = (ps.executeUpdate() > 0);
            }

            // (선택) 브루트포스 카운터 초기화가 필요하면 컬럼 존재 시에만 수행
            // 컬럼이 없으면 예외가 나도 무시하고 넘어가도록.
            try {
                String upd2 = "UPDATE users SET fail_count=0, last_fail_time=NULL WHERE id=?";
                try (PreparedStatement ps2 = conn.prepareStatement(upd2)) {
                    ps2.setString(1, sessionId);
                    ps2.executeUpdate();
                }
            } catch (Exception ignore) {
                // 컬럼 없으면 무시
            }

            if (updated) {
                out.println("<script>alert('비밀번호가 변경되었습니다.'); location.href='" + escJs(cp) + "/mypage/editInfo.jsp';</script>");
            } else {
                out.println("<script>alert('비밀번호 변경에 실패했습니다.'); history.back();</script>");
            }
            return;

        } catch (Exception e) {
            getServletContext().log("[updateAction.jsp] DB error (password)", e);
            out.println("<script>alert('서버 오류가 발생했습니다.'); history.back();</script>");
            return;
        }
    }

    // ===== mode=info: 회원정보 수정 (editInfo.jsp 폼 기준: email/address만) =====
    String email = request.getParameter("email");
    String address = request.getParameter("address");

    if (email == null || safe(email).isEmpty() || address == null || safe(address).isEmpty()) {
        // editInfo.jsp는 err 파라미터를 보여주므로 그 흐름 유지
        response.sendRedirect(cp + "/mypage/editInfo.jsp?err=필수%20항목을%20입력해%20주세요.");
        return;
    }

    try (Connection conn = ds.getConnection()) {
        String sql = "UPDATE users SET email=?, address=? WHERE id=?";
        try (PreparedStatement pstmt = conn.prepareStatement(sql)) {
            pstmt.setString(1, email);
            pstmt.setString(2, address);
            pstmt.setString(3, sessionId);

            int rows = pstmt.executeUpdate();
            if (rows > 0) {
                // 세션에도 필요하면 반영(현재는 name만 쓰는 경우가 많지만 일단 넣어둠)
                userMap.put("email", email);
                userMap.put("address", address);
                session.setAttribute("sks_current_user", userMap);

                out.println("<script>alert('수정이 완료되었습니다.'); location.href='" + escJs(cp) + "/mypage/mypage.jsp';</script>");
            } else {
                out.println("<script>alert('수정 처리에 실패했습니다.'); history.back();</script>");
            }
        }
    } catch (Exception e) {
        getServletContext().log("[updateAction.jsp] DB error (info)", e);
        out.println("<script>alert('서버 오류가 발생했습니다.'); history.back();</script>");
    }
%>

