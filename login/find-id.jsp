<%@ page language="java" contentType="text/html; charset=UTF-8" pageEncoding="UTF-8"%>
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
%>

<%
    request.setCharacterEncoding("UTF-8");
    String cp = request.getContextPath();

    String method = request.getMethod();
    String msg = null;
    String foundId = null;

    if ("POST".equalsIgnoreCase(method)) {
        String name = request.getParameter("name");
        String email = request.getParameter("email");

        if (name == null || email == null || name.trim().isEmpty() || email.trim().isEmpty()) {
            msg = "이름/이메일을 입력해 주세요.";
        } else {
            DataSource ds = null;
            try {
                ds = (DataSource) new InitialContext().lookup("java:comp/env/jdbc/HospitalDB");
            } catch (Exception e) {
                getServletContext().log("[find-id.jsp] JNDI lookup error", e);
            }

            if (ds == null) {
                msg = "서버 설정 오류가 발생했습니다.";
            } else {
                try (Connection conn = ds.getConnection()) {
                    String sql = "SELECT id FROM users WHERE name = ? AND email = ?";
                    try (PreparedStatement pstmt = conn.prepareStatement(sql)) {
                        pstmt.setString(1, name);
                        pstmt.setString(2, email);
                        try (ResultSet rs = pstmt.executeQuery()) {
                            if (rs.next()) {
                                foundId = rs.getString("id");
                            } else {
                                msg = "일치하는 정보가 없습니다.";
                            }
                        }
                    }
                } catch (Exception e) {
                    getServletContext().log("[find-id.jsp] DB error", e);
                    msg = "서버 오류가 발생했습니다.";
                }
            }
        }
    }
%>

<!DOCTYPE html>
<html>
<head>
    <meta charset="UTF-8">
    <title>ID 찾기</title>
    <script src="https://cdn.tailwindcss.com"></script>
</head>
<body class="bg-gray-50 min-h-screen">

<header class="bg-white border-b">
    <div class="max-w-4xl mx-auto px-6 py-4 flex justify-between items-center">
        <a href="<%= cp %>/index.jsp" class="font-extrabold text-xl">SKS 병원</a>
        <a href="<%= cp %>/login/login.jsp" class="text-sm text-gray-600 hover:text-gray-900">로그인</a>
    </div>
</header>

<main class="max-w-4xl mx-auto px-6 py-10">
    <div class="bg-white rounded-3xl shadow-sm border p-8">
        <h1 class="text-2xl font-extrabold mb-6">ID 찾기</h1>

        <% if (msg != null) { %>
            <div class="mb-6 p-4 rounded-2xl bg-red-50 border border-red-100 text-red-700 text-sm font-bold">
                <%= escHtml(msg) %>
            </div>
        <% } %>

        <% if (foundId != null) { %>
            <div class="mb-6 p-4 rounded-2xl bg-green-50 border border-green-100 text-green-700 text-sm font-bold">
                찾은 ID: <span class="underline"><%= escHtml(foundId) %></span>
            </div>
        <% } %>

        <form method="POST" action="find-id.jsp" class="space-y-4">
            <div>
                <label class="block text-sm font-bold text-gray-700 mb-1">이름</label>
                <input type="text" name="name" required class="w-full px-4 py-3 rounded-xl border focus:ring-2 focus:ring-blue-200 outline-none">
            </div>
            <div>
                <label class="block text-sm font-bold text-gray-700 mb-1">이메일</label>
                <input type="email" name="email" required class="w-full px-4 py-3 rounded-xl border focus:ring-2 focus:ring-blue-200 outline-none">
            </div>

            <div class="pt-2 flex justify-end gap-2">
                <a href="login.jsp" class="px-6 py-2.5 rounded-xl bg-white border font-bold hover:bg-gray-50">돌아가기</a>
                <button type="submit" class="px-6 py-2.5 rounded-xl bg-blue-600 text-white font-bold hover:bg-blue-700">찾기</button>
            </div>
        </form>
    </div>
</main>

</body>
</html>

