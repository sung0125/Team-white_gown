<%@ page contentType="text/html;charset=UTF-8" language="java" pageEncoding="UTF-8" %>
<%@ page import="java.sql.*" %>
<%@ page import="javax.naming.*" %>
<%@ page import="javax.sql.*" %>

<%!
    // JS 문자열 컨텍스트( alert('...'), location.href='...' ) 안전 이스케이프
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

    // ===== 입력 =====
    String pName  = request.getParameter("patient_name");   // 환자 성함
    String pBirth = request.getParameter("patient_birth");  // 생년월일 (YYYY-MM-DD)
    String tDate  = request.getParameter("test_date");      // 검사일자 (YYYY-MM-DD)  == 예약일자(appt_date)로 간주
    String tType  = request.getParameter("test_type");      // 검사종류
    String dNote  = request.getParameter("doctor_note");    // 소견 (optional)

    String msg = null;
    String goUrl = "manage_results.jsp";
    boolean goBack = false;

    // ===== 0) 필수값 검증 =====
    if (pName == null || pBirth == null || tDate == null || tType == null ||
        pName.trim().isEmpty() || pBirth.trim().isEmpty() || tDate.trim().isEmpty() || tType.trim().isEmpty()) {
        msg = "필수 항목을 입력해 주세요.";
        goBack = true;
    } else {

        // 날짜 파싱(형식 오류 방지)
        java.sql.Date birthDate = null;
        java.sql.Date testDate  = null;
        try {
            birthDate = java.sql.Date.valueOf(pBirth);
            testDate  = java.sql.Date.valueOf(tDate);
        } catch (Exception ex) {
            msg = "날짜 형식이 올바르지 않습니다.";
            goBack = true;
        }

        if (!goBack) {
            // ===== 1) JNDI DS =====
            DataSource ds = null;
            try {
                ds = (DataSource) new InitialContext().lookup("java:comp/env/jdbc/HospitalDB");
            } catch (Exception e) {
                getServletContext().log("[save_result_process.jsp] JNDI lookup error", e);
            }

            if (ds == null) {
                msg = "서버 설정 오류가 발생했습니다.";
                goBack = true;
            } else {
                try (Connection conn = ds.getConnection()) {

                    // ===== 2) 환자 확인: patients(name + birth_date) =====
                    Integer patientId = null;
                    String findPatientSql =
                        "SELECT patient_id FROM patients WHERE name = ? AND birth_date = ?";
                    try (PreparedStatement ps = conn.prepareStatement(findPatientSql)) {
                        ps.setString(1, pName);
                        ps.setDate(2, birthDate);
                        try (ResultSet rs = ps.executeQuery()) {
                            if (rs.next()) patientId = rs.getInt("patient_id");
                        }
                    }

                    if (patientId == null) {
                        msg = "환자 정보를 찾을 수 없습니다. (환자 성함/생년월일 확인)";
                        goBack = true;
                    } else {
                        // ===== 3) 예약 확인: appointments(name + appt_date) =====
                        // 규칙: 검사일자(test_date) == 예약일자(appt_date)
                        Integer apptId = null;
                        String findApptSql =
                            "SELECT id FROM appointments WHERE name = ? AND appt_date = ? ORDER BY id DESC LIMIT 1";
                        try (PreparedStatement ps2 = conn.prepareStatement(findApptSql)) {
                            ps2.setString(1, pName);
                            ps2.setDate(2, testDate);
                            try (ResultSet rs2 = ps2.executeQuery()) {
                                if (rs2.next()) apptId = rs2.getInt("id");
                            }
                        }

                        if (apptId == null) {
                            msg = "해당 날짜의 예약이 확인되지 않습니다. (검사일자=예약일자 규칙)";
                            goBack = true;
                        } else {
                            // ===== 4) 결과 저장: test_results =====
                            // (patient_id는 int, test_date는 date, test_type varchar, status 기본값 판독중이지만 여기선 판독완료로 저장)
                            String insertSql =
                                "INSERT INTO test_results (patient_id, test_date, test_type, status, doctor_note) " +
                                "VALUES (?, ?, ?, ?, ?)";

                            int rows = 0;
                            try (PreparedStatement ps3 = conn.prepareStatement(insertSql)) {
                                ps3.setInt(1, patientId);
                                ps3.setDate(2, testDate);
                                ps3.setString(3, tType);
                                ps3.setString(4, "판독완료");

                                if (dNote == null || dNote.trim().isEmpty()) {
                                    ps3.setNull(5, java.sql.Types.LONGVARCHAR);
                                } else {
                                    ps3.setString(5, dNote);
                                }

                                rows = ps3.executeUpdate();
                            }

                            if (rows > 0) {
                                msg = pName + "님의 결과가 등록되었습니다.";
                                getServletContext().log("[TEST] insert ok rows=" + rows
                                        + ", patient_id=" + patientId + ", appt_id=" + apptId
                                        + ", test_date=" + testDate + ", type=" + tType);
                            } else {
                                msg = "결과 등록에 실패했습니다.";
                                goBack = true;
                            }
                        }
                    }

                } catch (Exception e) {
                    getServletContext().log("[save_result_process.jsp] DB error", e);
                    msg = "서버 오류가 발생했습니다.";
                    goBack = true;
                }
            }
        }
    }

    if (msg == null) msg = "처리가 완료되었습니다.";
%>

<script>
    alert('<%= escJs(msg) %>');
    <% if (goBack) { %>
        history.back();
    <% } else { %>
        location.href = '<%= escJs(goUrl) %>';
    <% } %>
</script>

