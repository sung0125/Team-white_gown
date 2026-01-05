<%@ page contentType="text/html;charset=UTF-8" language="java" pageEncoding="UTF-8"%>
<%@ page import="java.util.*" %>
<%@ page import="java.sql.*" %>
<%@ page import="javax.naming.*" %>
<%@ page import="javax.sql.*" %>

<%!
    private static String escHtml(String s) {
        if (s == null) return "";
        StringBuilder sb = new StringBuilder(s.length() + 16);
        for (int i = 0; i < s.length(); i++) {
            char c = s.charAt(i);
            switch (c) {
                case '&': sb.append("&amp;"); break;
                case '<': sb.append("&lt;"); break;
                case '>': sb.append("&gt;"); break;
                case '"': sb.append("&quot;"); break;
                case '\'': sb.append("&#39;"); break;
                default: sb.append(c);
            }
        }
        return sb.toString();
    }
    private static String escAttr(String s) { return escHtml(s); }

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
    // ===== 0) 권한 체크 (의사 HCP만) =====
    Map<String, String> user = (Map<String, String>) session.getAttribute("sks_current_user");
    if (user == null || !"HCP".equals(user.get("role"))) {
%>
    <script>
        alert("의사(HCP) 권한이 필요한 페이지입니다.");
        location.href = "<%= escJs(request.getContextPath()) %>/login/login.jsp";
    </script>
<%
        return;
    }

    request.setCharacterEncoding("UTF-8");
    String cp = request.getContextPath();

    // ===== 1) 검색 파라미터 =====
    // name: 환자명(부분검색), date: 검사일자, status: 판독중/판독완료 등(부분 매칭)
    String qName = request.getParameter("name");
    String qDate = request.getParameter("date");
    String qStatus = request.getParameter("status");

    if (qName == null) qName = "";
    if (qStatus == null) qStatus = "";

    java.sql.Date dateFilter = null;
    if (qDate != null && !qDate.trim().isEmpty()) {
        try { dateFilter = java.sql.Date.valueOf(qDate); } catch (Exception ignore) {}
    }

    // ===== 2) DB 조회 =====
    List<Map<String, Object>> rows = new ArrayList<>();
    String errMsg = null;

    DataSource ds = null;
    try {
        ds = (DataSource) new InitialContext().lookup("java:comp/env/jdbc/HospitalDB");
    } catch (Exception e) {
        getServletContext().log("[manage_results.jsp] JNDI lookup error", e);
        errMsg = "서버 설정 오류가 발생했습니다.";
    }

    if (ds != null) {
        StringBuilder sql = new StringBuilder();
        sql.append("SELECT ")
           .append(" tr.result_id, tr.patient_id, tr.test_date, tr.test_type, tr.status, tr.doctor_note, ")
           .append(" p.name AS patient_name, p.birth_date, p.phone ")
           .append("FROM test_results tr ")
           .append("LEFT JOIN patients p ON p.patient_id = tr.patient_id ")
           .append("WHERE 1=1 ");

        // 환자명 검색 (부분)
        if (!qName.trim().isEmpty()) {
            sql.append(" AND p.name LIKE ? ");
        }
        // 검사일자 필터
        if (dateFilter != null) {
            sql.append(" AND tr.test_date = ? ");
        }
        // 상태 필터 (부분/정확 중 택1: 여기선 부분)
        if (!qStatus.trim().isEmpty()) {
            sql.append(" AND tr.status LIKE ? ");
        }

        sql.append(" ORDER BY tr.result_id DESC ");

        try (Connection conn = ds.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql.toString())) {

            int idx = 1;
            if (!qName.trim().isEmpty()) {
                ps.setString(idx++, "%" + qName.trim() + "%");
            }
            if (dateFilter != null) {
                ps.setDate(idx++, dateFilter);
            }
            if (!qStatus.trim().isEmpty()) {
                ps.setString(idx++, "%" + qStatus.trim() + "%");
            }

            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    Map<String, Object> m = new HashMap<>();
                    m.put("result_id", rs.getInt("result_id"));
                    m.put("patient_id", rs.getInt("patient_id"));
                    m.put("test_date", rs.getDate("test_date"));
                    m.put("test_type", rs.getString("test_type"));
                    m.put("status", rs.getString("status"));
                    m.put("doctor_note", rs.getString("doctor_note"));
                    m.put("patient_name", rs.getString("patient_name"));
                    m.put("birth_date", rs.getDate("birth_date"));
                    m.put("phone", rs.getString("phone"));
                    rows.add(m);
                }
            }
        } catch (Exception e) {
            getServletContext().log("[manage_results.jsp] DB error", e);
            errMsg = "서버 오류가 발생했습니다.";
        }
    }
%>

<!DOCTYPE html>
<html lang="ko">
<head>
    <meta charset="UTF-8">
    <title>SKS 병원 - 검사결과 목록</title>
    <meta name="viewport" content="width=device-width, initial-scale=1.0">

    <style>
        @import url('https://cdn.jsdelivr.net/gh/orioncactus/pretendard/dist/web/static/pretendard.css');
        :root{
            --primary:#2e6ee1;
            --bg:#f1f4f9;
            --text:#1e293b;
            --sub:#64748b;
            --border:#e2e8f0;
        }
        *{ box-sizing:border-box; -webkit-font-smoothing:antialiased; }
        body{
            margin:0;
            font-family:'Pretendard', sans-serif;
            background:var(--bg);
            color:var(--text);
        }
        .header{
            background:#fff;
            padding:12px 5%;
            border-bottom:1px solid var(--border);
            display:flex;
            align-items:center;
            justify-content:space-between;
            gap:12px;
        }
        .title{
            font-size:18px;
            font-weight:900;
        }
        .actions{
            display:flex;
            gap:8px;
            flex-wrap:wrap;
            justify-content:flex-end;
        }
        .btn{
            display:inline-flex;
            align-items:center;
            justify-content:center;
            padding:9px 12px;
            border-radius:10px;
            font-size:13px;
            font-weight:800;
            border:1px solid var(--border);
            background:#fff;
            color:var(--sub);
            cursor:pointer;
            text-decoration:none;
            transition:0.2s;
        }
        .btn:hover{ filter:brightness(0.98); }
        .btn-primary{
            background:var(--primary);
            border-color:var(--primary);
            color:#fff;
        }
        .wrap{
            width:94%;
            max-width:1050px;
            margin:18px auto 60px;
        }
        .card{
            background:#fff;
            border:1px solid var(--border);
            border-radius:16px;
            padding:16px;
            box-shadow:0 4px 18px rgba(0,0,0,0.03);
        }
        .filters{
            display:grid;
            grid-template-columns: 1fr 180px 180px auto;
            gap:10px;
            align-items:end;
            margin-bottom:14px;
        }
        label{
            font-size:12px;
            font-weight:800;
            color:var(--sub);
            display:block;
            margin-bottom:6px;
        }
        input, select{
            width:100%;
            padding:10px 12px;
            border:1px solid var(--border);
            border-radius:10px;
            font-size:14px;
            outline:none;
            transition:0.2s;
            background:#fff;
            font-family:'Pretendard', sans-serif;
        }
        input:focus, select:focus{
            border-color:var(--primary);
            box-shadow:0 0 0 3px rgba(46,110,225,0.10);
        }
        table{
            width:100%;
            border-collapse:separate;
            border-spacing:0;
            overflow:hidden;
            border:1px solid var(--border);
            border-radius:12px;
            background:#fff;
        }
        th, td{
            padding:11px 10px;
            border-bottom:1px solid var(--border);
            font-size:13px;
            vertical-align:top;
        }
        th{
            background:#f8fafc;
            color:#334155;
            text-align:left;
            font-weight:900;
        }
        tr:last-child td{ border-bottom:none; }
        .muted{ color:var(--sub); }
        .badge{
            display:inline-block;
            padding:4px 8px;
            border-radius:999px;
            font-weight:900;
            font-size:12px;
            border:1px solid var(--border);
            background:#fff;
            color:#334155;
        }
        .badge.done{ border-color: rgba(46,110,225,0.3); background: rgba(46,110,225,0.08); color: #1d4ed8; }
        .badge.wait{ border-color: rgba(100,116,139,0.3); background: rgba(100,116,139,0.08); color: #334155; }

        @media (max-width: 900px){
            .filters{ grid-template-columns: 1fr 1fr; }
        }
    </style>
</head>
<body>

<header class="header">
    <div class="title">🧪 검사결과 목록</div>
    <div class="actions">
	<a class="btn" href="<%= escAttr(cp) %>/index.jsp">메인페이지</a>
        <a class="btn" href="<%= escAttr(cp) %>/mypage/testResultManage.jsp">결과 등록</a>
        <a class="btn" href="<%= escAttr(cp) %>/mypage/mypage.jsp">뒤로가기</a>
    </div>
</header>

<div class="wrap">
    <div class="card">

        <form method="get" class="filters" action="manage_results.jsp">
            <div>
                <label>환자명</label>
                <input type="text" name="name" value="<%= escAttr(qName) %>" placeholder="예: 전성배">
            </div>
            <div>
                <label>검사일자</label>
                <input type="date" name="date" value="<%= escAttr(qDate == null ? "" : qDate) %>">
            </div>
            <div>
                <label>상태</label>
                <select name="status">
                    <option value="" <%= (qStatus.isEmpty() ? "selected" : "") %>>전체</option>
                    <option value="판독중" <%= ("판독중".equals(qStatus) ? "selected" : "") %>>판독중</option>
                    <option value="판독완료" <%= ("판독완료".equals(qStatus) ? "selected" : "") %>>판독완료</option>
                    <option value="결과확인가능" <%= ("결과확인가능".equals(qStatus) ? "selected" : "") %>>결과확인가능</option>
                </select>
            </div>
            <div style="display:flex; gap:8px;">
                <button class="btn btn-primary" type="submit">검색</button>
                <a class="btn" href="manage_results.jsp">초기화</a>
            </div>
        </form>

        <% if (errMsg != null) { %>
            <script>
                alert('<%= escJs(errMsg) %>');
            </script>
        <% } %>

        <div style="margin:10px 0; font-size:13px;" class="muted">
            총 <b><%= rows.size() %></b> 건
        </div>

        <table>
            <thead>
                <tr>
                    <th style="width:70px;">ID</th>
                    <th style="width:110px;">환자</th>
                    <th style="width:130px;">생년월일</th>
                    <th style="width:140px;">전화</th>
                    <th style="width:120px;">검사일</th>
                    <th style="width:160px;">검사종류</th>
                    <th style="width:110px;">상태</th>
                    <th>의사 소견</th>
                </tr>
            </thead>
            <tbody>
            <% if (rows.isEmpty()) { %>
                <tr>
                    <td colspan="8" class="muted" style="text-align:center; padding:18px;">
                        표시할 결과가 없습니다.
                    </td>
                </tr>
            <% } else { 
                for (Map<String, Object> r : rows) {
                    String status = (String) r.get("status");
                    String badgeCls = "badge";
                    if ("판독완료".equals(status) || "결과확인가능".equals(status)) badgeCls += " done";
                    else badgeCls += " wait";
            %>
                <tr>
                    <td><%= r.get("result_id") %></td>
                    <td>
                        <b><%= escHtml(String.valueOf(r.get("patient_name"))) %></b>
                        <div class="muted">PID: <%= r.get("patient_id") %></div>
                    </td>
                    <td><%= escHtml(String.valueOf(r.get("birth_date"))) %></td>
                    <td><%= escHtml(String.valueOf(r.get("phone"))) %></td>
                    <td><%= escHtml(String.valueOf(r.get("test_date"))) %></td>
                    <td><%= escHtml(String.valueOf(r.get("test_type"))) %></td>
                    <td><span class="<%= badgeCls %>"><%= escHtml(status) %></span></td>
                    <td style="white-space:pre-wrap;"><%= escHtml(String.valueOf(r.get("doctor_note"))) %></td>
                </tr>
            <%  } } %>
            </tbody>
        </table>

    </div>
</div>

</body>
</html>

