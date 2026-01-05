<%@ page language="java" contentType="application/json; charset=UTF-8" pageEncoding="UTF-8"%>
<%@ page import="java.sql.*, java.util.*" %>
<%@ page import="javax.naming.*" %>
<%@ page import="javax.sql.*" %>
<%@ page import="org.json.simple.*" %>

<%
    // 응답 설정
    response.setCharacterEncoding("UTF-8");
    response.setHeader("Access-Control-Allow-Origin", "*");

    String startParam = request.getParameter("start");
    String endParam = request.getParameter("end");
    String dept = request.getParameter("dept");

    String startDate = (startParam != null && startParam.length() >= 10) ? startParam.substring(0, 10) : "";
    String endDate   = (endParam != null && endParam.length() >= 10) ? endParam.substring(0, 10) : "";

    JSONArray jsonList = new JSONArray();

    // 입력값 최소 검증: 날짜가 비어있으면 빈 배열 반환(프론트 에러 방지)
    if (startDate.isEmpty() || endDate.isEmpty()) {
        out.print(jsonList.toJSONString());
        return;
    }

    DataSource ds = null;

    try {
        // ✅ JNDI DataSource 로드 (DB URL/계정/비번 하드코딩 제거)
        ds = (DataSource) new InitialContext().lookup("java:comp/env/jdbc/HospitalDB");

        String sql = "SELECT id, name, appt_date, appt_time, department, status, symptom " +
                     "FROM appointments " +
                     "WHERE appt_date >= ? AND appt_date <= ?";

        boolean hasDept = (dept != null && !dept.trim().isEmpty());
        if (hasDept) {
            sql += " AND department = ?";
        }

        try (Connection conn = ds.getConnection();
             PreparedStatement pstmt = conn.prepareStatement(sql)) {

            pstmt.setString(1, startDate);
            pstmt.setString(2, endDate);
            if (hasDept) {
                pstmt.setString(3, dept.trim());
            }

            try (ResultSet rs = pstmt.executeQuery()) {
                while (rs.next()) {
                    JSONObject obj = new JSONObject();
                    String date = rs.getString("appt_date"); // "2026-01-03"
                    String time = rs.getString("appt_time"); // "14:30:00"

                    String status = rs.getString("status");
                    String department = rs.getString("department");
                    String name = rs.getString("name");

                    obj.put("id", rs.getString("id"));
                    obj.put("title", "[" + department + "] " + name);
                    obj.put("start", date + "T" + time); // FullCalendar용 T 포맷
                    obj.put("status", status);
                    obj.put("symptom", rs.getString("symptom"));
                    obj.put("color", "예약완료".equals(status) ? "#2563eb" : "#94a3b8");

                    jsonList.add(obj);
                }
            }
        }

        out.print(jsonList.toJSONString());

    } catch (Exception e) {
        // 서버 로그에만 남기고(노출 최소화), 응답은 JSON으로 통일
        getServletContext().log("[getAppointmentJson.jsp] error", e);

        JSONObject err = new JSONObject();
        err.put("error", "DB_ERROR");
        err.put("message", "failed_to_load_appointments");
        jsonList.clear();
        jsonList.add(err);

        out.print(jsonList.toJSONString());
    }
%>
