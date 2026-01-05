<%@ page contentType="text/plain; charset=UTF-8" language="java" %>
<%@ page import="java.sql.*" %>
<%@ page import="java.util.*" %>
<%@ page import="javax.naming.*" %>
<%@ page import="javax.sql.*" %>

<%!
    // JS 응답은 SUCCESS/FAIL 텍스트만 내려도 되지만, 안전상 로그만 남김.
    private static String safe(String s) { return (s == null ? "" : s); }
%>

<%
    request.setCharacterEncoding("UTF-8");
    String action = request.getParameter("action");
    if (action == null) action = "search";

    // 세션 사용자 확인
    Object userObj = session.getAttribute("sks_current_user");
    if (userObj == null || !(userObj instanceof Map)) {
        // 비로그인: search면 다시 페이지로, ajax면 FAIL
        if ("cancel_ajax".equals(action)) {
            out.print("FAIL");
        } else {
            request.setAttribute("message", "로그인이 필요합니다.");
            RequestDispatcher rd = request.getRequestDispatcher("appointment-lookup.jsp");
            rd.forward(request, response);
        }
        return;
    }

    Map<String, Object> userMap = (Map<String, Object>) userObj;
    String loginId = String.valueOf(userMap.get("id"));
    String loginName = String.valueOf(userMap.get("name"));

    DataSource ds = null;
    try {
        ds = (DataSource) new InitialContext().lookup("java:comp/env/jdbc/HospitalDB");
    } catch (Exception e) {
        getServletContext().log("[appointment-lookup_back.jsp] JNDI lookup error", e);
    }

    if (ds == null) {
        if ("cancel_ajax".equals(action)) out.print("FAIL");
        else {
            request.setAttribute("message", "서버 설정 오류가 발생했습니다.");
            RequestDispatcher rd = request.getRequestDispatcher("appointment-lookup.jsp");
            rd.forward(request, response);
        }
        return;
    }

    // =========================
    // 1) AJAX 취소 처리
    // =========================
    if ("cancel_ajax".equals(action)) {
        String apptId = request.getParameter("appointmentId");
        if (apptId == null || apptId.trim().isEmpty()) {
            out.print("FAIL");
            return;
        }

        // 본인 예약만 취소 가능(이름 기준) + 상태가 예약완료일 때만
        String sql = "UPDATE appointments SET status='취소됨' WHERE id=? AND name=? AND status='예약완료'";
        try (Connection conn = ds.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {

            ps.setLong(1, Long.parseLong(apptId));
            ps.setString(2, loginName);

            int rows = ps.executeUpdate();
            out.print(rows > 0 ? "SUCCESS" : "FAIL");
        } catch (Exception e) {
            getServletContext().log("[appointment-lookup_back.jsp] cancel_ajax error", e);
            out.print("FAIL");
        }
        return;
    }

    // =========================
    // 2) 예약 조회(search)
    // =========================
    // appointment-lookup.jsp에서 넘어오는 값
    String searchName = request.getParameter("searchName");       // hidden (세션명)
    String searchPassword = request.getParameter("searchPassword"); // 입력 pw

    // 검색 이름이 비어있으면 세션 이름으로 강제
    if (searchName == null || searchName.trim().isEmpty()) searchName = loginName;

    if (searchPassword == null || searchPassword.trim().isEmpty()) {
        request.setAttribute("message", "비밀번호를 입력해 주세요.");
        RequestDispatcher rd = request.getRequestDispatcher("appointment-lookup.jsp");
        rd.forward(request, response);
        return;
    }

    // (A) users.pwd 가져오기
    String dbHash = null;
    try (Connection conn = ds.getConnection()) {
        try (PreparedStatement ps = conn.prepareStatement("SELECT pwd FROM users WHERE id=?")) {
            ps.setString(1, loginId);
            try (ResultSet rs = ps.executeQuery()) {
                if (rs.next()) dbHash = rs.getString("pwd");
            }
        }

        if (dbHash == null) {
            request.setAttribute("searched", true);
            RequestDispatcher rd = request.getRequestDispatcher("appointment-lookup.jsp");
            rd.forward(request, response);
            return;
        }

        // (B) BCrypt 검증 (jbcrypt jar가 있어야 함)
        boolean ok = false;
        try {
            // 동적 로드 (컴파일 에러 방지)
            Class<?> bc = Class.forName("org.mindrot.jbcrypt.BCrypt");
            java.lang.reflect.Method checkpw = bc.getMethod("checkpw", String.class, String.class);
            ok = (Boolean) checkpw.invoke(null, searchPassword, dbHash);
        } catch (Exception e) {
            // bcrypt 라이브러리 미존재/오류 시 -> 실패 처리(보안상 true로 하면 안됨)
            getServletContext().log("[appointment-lookup_back.jsp] BCrypt check error", e);
            ok = false;
        }

        if (!ok) {
            request.setAttribute("searched", true);
            RequestDispatcher rd = request.getRequestDispatcher("appointment-lookup.jsp");
            rd.forward(request, response);
            return;
        }

        // (C) 예약 조회: appointments 테이블/컬럼명 맞춤
        String sql =
            "SELECT id, name, department, appt_date, appt_time, status, symptom " +
            "FROM appointments " +
            "WHERE name=? " +
            "ORDER BY appt_date DESC, appt_time DESC";

        List<Map<String, String>> list = new ArrayList<>();
        try (PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, searchName);
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    Map<String, String> row = new HashMap<>();
                    row.put("id", String.valueOf(rs.getLong("id")));
                    row.put("name", safe(rs.getString("name")));
                    row.put("department", safe(rs.getString("department")));
                    row.put("appt_date", safe(String.valueOf(rs.getDate("appt_date"))));
                    row.put("appt_time", safe(String.valueOf(rs.getTime("appt_time"))));
                    row.put("status", safe(rs.getString("status")));
                    row.put("symptom", safe(rs.getString("symptom")));
                    list.add(row);
                }
            }
        }

        request.setAttribute("searchResults", list);
        request.setAttribute("searched", true);
        RequestDispatcher rd = request.getRequestDispatcher("appointment-lookup.jsp");
        rd.forward(request, response);
        return;

    } catch (Exception e) {
        getServletContext().log("[appointment-lookup_back.jsp] DB error", e);
        request.setAttribute("message", "서버 오류가 발생했습니다.");
        RequestDispatcher rd = request.getRequestDispatcher("appointment-lookup.jsp");
        rd.forward(request, response);
    }
%>

