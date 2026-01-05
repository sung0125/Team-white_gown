<%@ page contentType="text/html;charset=UTF-8" language="java" %>
<%@ page import="java.util.*, java.sql.*" %>
<%@ page import="javax.naming.*" %>
<%@ page import="javax.sql.*" %>

<%
    request.setCharacterEncoding("UTF-8");

    String patientId = request.getParameter("patient_id");
    String password  = request.getParameter("password");
    String mode      = request.getParameter("mode");
    String resultId  = request.getParameter("result_id");

    DataSource ds = null;
    try {
        ds = (DataSource) new InitialContext().lookup("java:comp/env/jdbc/HospitalDB");
    } catch (Exception e) {
        getServletContext().log("[test-results_back.jsp] JNDI lookup error", e);
    }

    if (ds == null) {
        request.setAttribute("message", "서버 설정 오류가 발생했습니다.");
        RequestDispatcher rd = request.getRequestDispatcher("test-results.jsp");
        rd.forward(request, response);
        return;
    }

    // ✅ patient_id가 없거나 비어있으면: 사용자에게 내부사유 노출 금지
    if (patientId == null || patientId.trim().isEmpty()) {
        request.setAttribute("message", "조회된 검사 내역이 없습니다.");
        request.setAttribute("searchResults", new ArrayList<Map<String,String>>());
        RequestDispatcher rd = request.getRequestDispatcher("test-results.jsp");
        rd.forward(request, response);
        return;
    }

    try (Connection conn = ds.getConnection()) {

        // detail mode
        if ("detail".equals(mode)) {
            if (resultId == null || resultId.trim().isEmpty()) {
                request.setAttribute("message", "조회된 검사 내역이 없습니다.");
                request.setAttribute("searchResults", new ArrayList<Map<String,String>>());
                RequestDispatcher rd = request.getRequestDispatcher("test-results.jsp");
                rd.forward(request, response);
                return;
            }

            String detailSql =
                "SELECT result_id, patient_id, test_type, test_date, status, doctor_note " +
                "FROM test_results WHERE result_id = ? AND patient_id = ?";

            Map<String, String> detail = null;
            try (PreparedStatement ps = conn.prepareStatement(detailSql)) {
                ps.setString(1, resultId);
                ps.setString(2, patientId);
                try (ResultSet rs = ps.executeQuery()) {
                    if (rs.next()) {
                        detail = new HashMap<>();
                        detail.put("result_id", rs.getString("result_id"));
                        detail.put("patient_id", rs.getString("patient_id"));
                        detail.put("test_type",  rs.getString("test_type"));
                        detail.put("test_date",  rs.getString("test_date"));
                        detail.put("status",     rs.getString("status"));
                        detail.put("doctor_note",rs.getString("doctor_note"));
                    }
                }
            }

            request.setAttribute("detail", detail);
            request.setAttribute("searchResults", null);
            RequestDispatcher rd = request.getRequestDispatcher("test-results.jsp?mode=detail");
            rd.forward(request, response);
            return;
        }

        // list mode
        String listSql =
            "SELECT result_id, patient_id, test_type, test_date, status " +
            "FROM test_results WHERE patient_id = ? ORDER BY test_date DESC";

        List<Map<String, String>> list = new ArrayList<>();
        try (PreparedStatement ps = conn.prepareStatement(listSql)) {
            ps.setString(1, patientId);
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    Map<String, String> row = new HashMap<>();
                    row.put("result_id", rs.getString("result_id"));
                    row.put("patient_id", rs.getString("patient_id"));
                    row.put("test_type",  rs.getString("test_type"));
                    row.put("test_date",  rs.getString("test_date"));
                    row.put("status",     rs.getString("status"));
                    list.add(row);
                }
            }
        }

        request.setAttribute("searchResults", list);

        // ✅ 목록이 비어있을 때도 내부사유 노출 X
        if (list == null || list.isEmpty()) {
            request.setAttribute("message", "조회된 검사 내역이 없습니다.");
        } else {
            request.setAttribute("message", null);
        }

        RequestDispatcher rd = request.getRequestDispatcher("test-results.jsp");
        rd.forward(request, response);

    } catch (Exception e) {
        getServletContext().log("[test-results_back.jsp] error", e);
        request.setAttribute("message", "서버 오류가 발생했습니다.");
        RequestDispatcher rd = request.getRequestDispatcher("test-results.jsp");
        rd.forward(request, response);
    }
%>

