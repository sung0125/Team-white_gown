<%@ page language="java" contentType="text/html; charset=UTF-8" pageEncoding="UTF-8"%>
<%@ page import="java.sql.*" %>
<%@ page import="java.util.*" %>
<%@ page import="javax.naming.*" %>
<%@ page import="javax.sql.*" %>
<%@ taglib prefix="c" uri="http://java.sun.com/jsp/jstl/core" %>

<%!
    // ===== XSS helpers =====
    public static String nvl(String s) { return (s == null) ? "" : s; }

    // HTML text context escape (for visible text)
    public static String escHtml(String s) {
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

    // HTML attribute context escape
    public static String escAttr(String s) {
        return escHtml(s); // basic is enough for attributes here
    }

    // JS string escape for alert/location.href
    public static String escJs(String s) {
        if (s == null) return "";
        StringBuilder sb = new StringBuilder(s.length() + 16);
        for (int i = 0; i < s.length(); i++) {
            char c = s.charAt(i);
            switch (c) {
                case '\\': sb.append("\\\\"); break;
                case '\'': sb.append("\\'"); break;
                case '"': sb.append("\\\""); break;
                case '\r': sb.append("\\r"); break;
                case '\n': sb.append("\\n"); break;
                case '\t': sb.append("\\t"); break;
                case '\b': sb.append("\\b"); break;
                case '\f': sb.append("\\f"); break;
                case '<': sb.append("\\u003C"); break;
                case '>': sb.append("\\u003E"); break;
                case '&': sb.append("\\u0026"); break;
                default:
                    if (c < 0x20) sb.append(String.format("\\u%04X", (int)c));
                    else sb.append(c);
            }
        }
        return sb.toString();
    }
%>

<%
    request.setCharacterEncoding("UTF-8");
    String cp = request.getContextPath();

    // ====== JNDI DataSource ======
    DataSource ds = null;
    try {
        ds = (DataSource) new InitialContext().lookup("java:comp/env/jdbc/HospitalDB");
    } catch (Exception e) {
        e.printStackTrace();
    }

    // ===== Search / Paging =====
    String pageStr = request.getParameter("page");
    int pageNum = 1;
    try { if (pageStr != null) pageNum = Integer.parseInt(pageStr); } catch(Exception ignore) {}
    if (pageNum < 1) pageNum = 1;

    String searchType = nvl(request.getParameter("type")).trim();
    String keyword = nvl(request.getParameter("keyword")).trim();

    int pageSize = 10;
    int offset = (pageNum - 1) * pageSize;

    List<Map<String, Object>> list = new ArrayList<>();
    int totalCount = 0;
    int totalPage = 1;

    if (ds == null) {
        out.println("<script>alert('서버 설정 오류가 발생했습니다.'); location.href='" + cp + "/index.jsp';</script>");
        return;
    }

    String whereSql = "";
    List<String> params = new ArrayList<>();

    if (!keyword.isEmpty()) {
        if ("title".equals(searchType)) {
            whereSql = " WHERE title LIKE ? ";
            params.add("%" + keyword + "%");
        } else if ("writer".equals(searchType)) {
            whereSql = " WHERE writer_name LIKE ? OR writer LIKE ? ";
            params.add("%" + keyword + "%");
            params.add("%" + keyword + "%");
        } else {
            // default: title + content
            whereSql = " WHERE title LIKE ? OR content LIKE ? ";
            params.add("%" + keyword + "%");
            params.add("%" + keyword + "%");
        }
    }

    try (Connection conn = ds.getConnection()) {
        // count
        String cntSql = "SELECT COUNT(*) FROM board " + whereSql;
        try (PreparedStatement ps = conn.prepareStatement(cntSql)) {
            for (int i = 0; i < params.size(); i++) ps.setString(i+1, params.get(i));
            try (ResultSet rs = ps.executeQuery()) {
                if (rs.next()) totalCount = rs.getInt(1);
            }
        }

        totalPage = (int)Math.ceil(totalCount / (double)pageSize);
        if (totalPage < 1) totalPage = 1;
        if (pageNum > totalPage) pageNum = totalPage;
        offset = (pageNum - 1) * pageSize;

        // list
        String listSql =
            "SELECT idx, title, writer, writer_name, reg_date, hit, is_notice, is_secret " +
            "FROM board " + whereSql +
            " ORDER BY is_notice DESC, idx DESC LIMIT ? OFFSET ?";

        try (PreparedStatement ps = conn.prepareStatement(listSql)) {
            int p = 1;
            for (String v : params) ps.setString(p++, v);
            ps.setInt(p++, pageSize);
            ps.setInt(p++, offset);

            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    Map<String, Object> row = new HashMap<>();
                    row.put("idx", rs.getInt("idx"));
                    row.put("title", rs.getString("title"));
                    row.put("writer", rs.getString("writer"));
                    row.put("writer_name", rs.getString("writer_name"));
                    row.put("reg_date", rs.getTimestamp("reg_date"));
                    row.put("hit", rs.getInt("hit"));
                    row.put("is_notice", rs.getInt("is_notice"));
                    row.put("is_secret", rs.getInt("is_secret"));
                    list.add(row);
                }
            }
        }

    } catch (Exception e) {
        e.printStackTrace();
        out.println("<script>alert('서버 오류가 발생했습니다.'); history.back();</script>");
        return;
    }
%>

<!DOCTYPE html>
<html>
<head>
    <meta charset="UTF-8">
    <title>SKS 병원 - 게시판</title>
    <script src="https://cdn.tailwindcss.com"></script>
    <script src="https://unpkg.com/lucide@latest"></script>
    <style>
        @import url('https://cdn.jsdelivr.net/gh/orioncactus/pretendard/dist/web/static/pretendard.css');
        :root { --navy-dark:#202429; --blue-point:#2e6ee1; --bg-light:#f1f4f9; }
        * { box-sizing:border-box; -webkit-font-smoothing:antialiased; }
        body { margin:0; padding:0; font-family:'Pretendard', sans-serif; background-color:var(--bg-light); color:var(--navy-dark); }
        header { background:#fff; padding:18px 0; border-bottom:1px solid #e5e7eb; }
        .logo-link { display:flex; align-items:center; text-decoration:none; color:var(--navy-dark); }
        .logo-box { width:38px; height:38px; background:var(--blue-point); border-radius:8px; display:flex; align-items:center; justify-content:center; color:white; font-weight:bold; margin-right:12px; font-size:22px; }
        .logo-text { font-size:26px; font-weight:800; letter-spacing:-1px; }
    </style>
</head>
<body class="bg-gray-50 min-h-screen pb-20">
<header class="mb-8">
    <div class="mx-auto max-w-4xl px-4 flex justify-between items-center">
        <a href="<%= cp %>/index.jsp" class="logo-link">
            <div class="logo-box">S</div>
            <div class="logo-text">SKS 병원</div>
        </a>
        <a href="boardWrite.jsp" class="bg-blue-600 text-white px-5 py-2.5 rounded-xl font-bold hover:bg-blue-700 shadow">
            글쓰기
        </a>
    </div>
</header>

<div class="max-w-4xl mx-auto px-4">

    <form method="GET" action="boardList.jsp" class="bg-white rounded-2xl p-4 border border-gray-100 shadow-sm mb-6 flex flex-wrap gap-2 items-center">
        <select name="type" class="border rounded-xl px-3 py-2 text-sm">
            <option value="" <%= searchType.isEmpty() ? "selected" : "" %>>전체</option>
            <option value="title" <%= "title".equals(searchType) ? "selected" : "" %>>제목</option>
            <option value="writer" <%= "writer".equals(searchType) ? "selected" : "" %>>작성자</option>
        </select>
        <input type="text" name="keyword" value="<%= escAttr(keyword) %>" placeholder="검색어"
               class="flex-1 border rounded-xl px-3 py-2 text-sm min-w-[180px]">
        <button type="submit" class="bg-gray-900 text-white px-4 py-2 rounded-xl font-bold text-sm">검색</button>
        <a href="boardList.jsp" class="bg-white border px-4 py-2 rounded-xl font-bold text-sm hover:bg-gray-50">초기화</a>
    </form>

    <div class="bg-white rounded-3xl border border-gray-100 shadow-sm overflow-hidden">
        <div class="p-5 border-b bg-gray-50 flex justify-between items-center">
            <div class="font-extrabold text-gray-900">게시판</div>
            <div class="text-sm text-gray-500">총 <span class="font-bold text-blue-600"><%= totalCount %></span> 건</div>
        </div>

        <table class="w-full text-sm">
            <thead class="bg-white">
            <tr class="text-gray-500 border-b">
                <th class="px-4 py-3 text-left w-20">번호</th>
                <th class="px-4 py-3 text-left">제목</th>
                <th class="px-4 py-3 text-left w-40">작성자</th>
                <th class="px-4 py-3 text-left w-40">작성일</th>
                <th class="px-4 py-3 text-left w-24">조회</th>
            </tr>
            </thead>
            <tbody>
            <% if (list.isEmpty()) { %>
                <tr>
                    <td colspan="5" class="px-4 py-10 text-center text-gray-400 italic">게시글이 없습니다.</td>
                </tr>
            <% } else {
                for (Map<String, Object> row : list) {
                    int idx = (Integer)row.get("idx");
                    String title = (String)row.get("title");
                    String writerName = (String)row.get("writer_name");
                    String writer = (String)row.get("writer");
                    Timestamp reg = (Timestamp)row.get("reg_date");
                    int hit = (Integer)row.get("hit");
                    int isNotice = (Integer)row.get("is_notice");
                    int isSecret = (Integer)row.get("is_secret");
            %>
                <tr class="border-b hover:bg-gray-50 transition">
                    <td class="px-4 py-4 text-gray-500"><%= idx %></td>
                    <td class="px-4 py-4">
                        <a href="boardView.jsp?idx=<%= idx %>" class="font-bold text-gray-900 hover:text-blue-600">
                            <% if (isNotice == 1) { %>
                                <span class="bg-red-100 text-red-600 px-2 py-0.5 rounded-full text-xs font-bold mr-2">공지</span>
                            <% } %>
                            <% if (isSecret == 1) { %>
                                <span class="bg-gray-100 text-gray-500 px-2 py-0.5 rounded-full text-xs font-bold mr-2">비밀</span>
                            <% } %>
                            <%= escHtml(title) %>
                        </a>
                    </td>
                    <td class="px-4 py-4 text-gray-700"><%= escHtml(writerName) %>(<%= escHtml(writer) %>)</td>
                    <td class="px-4 py-4 text-gray-500"><%= (reg != null ? reg.toString() : "") %></td>
                    <td class="px-4 py-4 text-gray-500"><%= hit %></td>
                </tr>
            <%  } } %>
            </tbody>
        </table>
    </div>

    <div class="flex justify-center mt-8 gap-2">
        <%
            // pagination (keep search params)
            String qsType = searchType.isEmpty() ? "" : "&type=" + java.net.URLEncoder.encode(searchType, "UTF-8");
            String qsKey = keyword.isEmpty() ? "" : "&keyword=" + java.net.URLEncoder.encode(keyword, "UTF-8");

            int start = Math.max(1, pageNum - 2);
            int end = Math.min(totalPage, pageNum + 2);

            if (pageNum > 1) {
        %>
            <a class="px-4 py-2 rounded-xl border bg-white hover:bg-gray-50 text-sm"
               href="boardList.jsp?page=<%= (pageNum-1) %><%= qsType %><%= qsKey %>">이전</a>
        <% } %>

        <% for (int p = start; p <= end; p++) { %>
            <a class="px-4 py-2 rounded-xl border text-sm <%= (p==pageNum ? "bg-blue-600 text-white border-blue-600" : "bg-white hover:bg-gray-50") %>"
               href="boardList.jsp?page=<%= p %><%= qsType %><%= qsKey %>"><%= p %></a>
        <% } %>

        <% if (pageNum < totalPage) { %>
            <a class="px-4 py-2 rounded-xl border bg-white hover:bg-gray-50 text-sm"
               href="boardList.jsp?page=<%= (pageNum+1) %><%= qsType %><%= qsKey %>">다음</a>
        <% } %>
    </div>

</div>

<script>
    lucide.createIcons();
</script>
</body>
</html>

