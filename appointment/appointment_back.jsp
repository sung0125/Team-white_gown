<%@ page contentType="text/html;charset=UTF-8" language="java" %>
<%@ page import="java.sql.*" %>
<%@ page import="javax.naming.*" %>
<%@ page import="javax.sql.*" %>

<%!
    private static String escJs(String s) {
        if (s == null) return "";
        StringBuilder sb = new StringBuilder(s.length() + 16);
        for (int i = 0; i < s.length(); i++) {
            char c = s.charAt(i);
            switch (c) {
                case '\\': sb.append("\\\\"); break;
                case '\'': sb.append("\\'"); break;
                case '"':  sb.append("\\\""); break;
                case '\r': break;
                case '\n': sb.append("\\n"); break;
                case '\t': sb.append("\\t"); break;
                case '\b': sb.append("\\b"); break;
                case '\f': sb.append("\\f"); break;
                case '<':  sb.append("\\x3C"); break;
                case '>':  sb.append("\\x3E"); break;
                case '&':  sb.append("\\x26"); break;
                default:   sb.append(c);
            }
        }
        return sb.toString();
    }
%>

<%
    request.setCharacterEncoding("UTF-8");

    String name = request.getParameter("name");
    String phone = request.getParameter("phone");
    String department = request.getParameter("department");
    String date = request.getParameter("date");   // "YYYY-MM-DD"
    String time = request.getParameter("time");   // "HH:MM:SS"
    String symptom = request.getParameter("symptom");

    String msg = null;
    String goUrl = null;
    boolean goHistoryBack = false;

    String cp = request.getContextPath();

    // 1) JNDI DataSource 로드
    DataSource ds = null;
    try {
        ds = (DataSource) new InitialContext().lookup("java:comp/env/jdbc/HospitalDB");
    } catch (Exception e) {
        getServletContext().log("[appointment_back.jsp] JNDI lookup error", e);
    }

    // 2) 기본 검증
    if (ds == null) {
        msg = "서버 설정 오류가 발생했습니다.";
        goHistoryBack = true;
    } else if (name == null || phone == null || department == null || date == null || time == null
            || name.trim().isEmpty() || phone.trim().isEmpty() || department.trim().isEmpty()
            || date.trim().isEmpty() || time.trim().isEmpty()) {
        msg = "필수 항목을 입력해 주세요.";
        goHistoryBack = true;
    } else {
        // 3) DB 저장
        try (Connection conn = ds.getConnection()) {

            // ✅ 스키마에 맞게: appt_date, appt_time
            // status/created_at은 DEFAULT가 있으니 넣지 않아도 됨
            String sql =
                "INSERT INTO appointments (name, phone, department, appt_date, appt_time, symptom) " +
                "VALUES (?, ?, ?, ?, ?, ?)";

            try (PreparedStatement pstmt = conn.prepareStatement(sql)) {
                pstmt.setString(1, name);
                pstmt.setString(2, phone);
                pstmt.setString(3, department);

                // ✅ DATE/TIME 타입에 맞게
                pstmt.setDate(4, java.sql.Date.valueOf(date));   // "YYYY-MM-DD"
                pstmt.setTime(5, java.sql.Time.valueOf(time));   // "HH:MM:SS"

                // symptom은 nullable이므로 null 처리
                if (symptom == null || symptom.trim().isEmpty()) {
                    pstmt.setNull(6, java.sql.Types.LONGVARCHAR);
                } else {
                    pstmt.setString(6, symptom);
                }

                int rows = pstmt.executeUpdate();
                if (rows > 0) {
                    msg = "예약이 완료되었습니다.";
                    goUrl = cp + "/index.jsp";
                    getServletContext().log("[APPT] insert rows=" + rows + ", name=" + name + ", dept=" + department);
                } else {
                    msg = "예약 처리에 실패했습니다.";
                    goHistoryBack = true;
                }
            }

        } catch (Exception e) {
            getServletContext().log("[appointment_back.jsp] DB error", e);
            msg = "서버 오류가 발생했습니다.";
            goHistoryBack = true;
        }
    }

    if (msg == null) msg = "처리가 완료되었습니다.";
%>

<script>
    alert('<%= escJs(msg) %>');
    <% if (goHistoryBack) { %>
        history.back();
    <% } else { %>
        location.href = '<%= escJs(goUrl == null ? (cp + "/appointment/appointment.jsp") : goUrl) %>';
    <% } %>
</script>

