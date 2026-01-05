<%@ page language="java" contentType="text/html; charset=UTF-8" pageEncoding="UTF-8"%>
<%@ page import="java.sql.*" %>
<%@ page import="java.util.*" %>
<%@ page import="javax.sql.*" %>
<%@ page import="javax.naming.*" %>

<%!
    // ===== Output Escapers (XSS 방지) =====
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
                case '\'': sb.append("&#x27;"); break;
                default: sb.append(c);
            }
        }
        return sb.toString();
    }

    // HTML attribute 컨텍스트 (value="", data-*)
    private static String escAttr(String s) {
        // escHtml로 대부분 커버 + backtick 정도만 추가 차단
        String out = escHtml(s);
        return out.replace("`", "&#x60;");
    }
%>

<%
    request.setCharacterEncoding("UTF-8");

    String cp = request.getContextPath();

    // 관리자 체크
    Map<String, String> currentUser = (Map<String, String>) session.getAttribute("sks_current_user");
    if (currentUser == null || !"ADMIN".equals(currentUser.get("role"))) {
        out.println("<script>alert('관리자만 접근 가능합니다.'); location.href='" + cp + "/index.jsp';</script>");
        return;
    }

    List<Map<String, String>> userList = new ArrayList<>();

    try {
        InitialContext ic = new InitialContext();
        DataSource ds = (DataSource) ic.lookup("java:comp/env/jdbc/HospitalDB");

        // 관리자를 제외한 전체 유저 조회
        String sql = "SELECT id, name, birth, role, created_at FROM users WHERE role != 'ADMIN' ORDER BY created_at DESC";

        try (Connection conn = ds.getConnection();
             PreparedStatement pstmt = conn.prepareStatement(sql);
             ResultSet rs = pstmt.executeQuery()) {

            while (rs.next()) {
                Map<String, String> map = new HashMap<>();
                map.put("id", rs.getString("id"));
                map.put("name", rs.getString("name"));
                map.put("birth", rs.getString("birth"));
                map.put("role", rs.getString("role"));
                map.put("created_at", rs.getString("created_at"));
                userList.add(map);
            }
        }

    } catch (Exception e) {
        // 사용자에게 상세 노출 X (서버 로그로만)
        getServletContext().log("[userRoleList.jsp] error", e);
    }
%>

<!DOCTYPE html>
<html>
<head>
    <meta charset="UTF-8">
    <title>사용자 권한 관리 - SKS 병원</title>
    <script src="https://cdn.tailwindcss.com"></script>
    <script src="https://unpkg.com/lucide@latest"></script>
    <style>
        @import url('https://cdn.jsdelivr.net/gh/orioncactus/pretendard/dist/web/static/pretendard.css');
        body { font-family: 'Pretendard', sans-serif; background-color: #f1f4f9; }
    </style>
</head>
<body class="p-8">

<div class="max-w-5xl mx-auto">
    <div class="flex items-center justify-between mb-8">
        <div>
            <h1 class="text-2xl font-black text-gray-900 flex items-center gap-2">
                <i data-lucide="shield-check" class="text-blue-600"></i> 사용자 권한 설정
            </h1>
            <p class="text-gray-500 mt-1">회원의 등급을 USER, HCP(의료진)으로 변경할 수 있습니다.</p>
        </div>
        <a href="mypage.jsp" class="text-sm font-bold text-gray-500 hover:text-gray-800 transition">마이페이지로 돌아가기</a>
    </div>

    <div class="bg-white rounded-2xl shadow-sm border border-gray-200 overflow-hidden">
        <table class="w-full text-left">
            <thead class="bg-gray-50 border-b border-gray-100 text-gray-600 text-sm font-semibold">
                <tr>
                    <th class="px-6 py-4">아이디</th>
                    <th class="px-6 py-4">이름</th>
                    <th class="px-6 py-4">생년월일</th>
                    <th class="px-6 py-4">가입일</th>
                    <th class="px-6 py-4 text-center">현재 권한</th>
                    <th class="px-6 py-4 text-center">권한 변경</th>
                </tr>
            </thead>
            <tbody class="divide-y divide-gray-50">
                <%
                    for (Map<String, String> user : userList) {
                        String createdAt = user.get("created_at");
                        String createdAt10 = "-";
                        if (createdAt != null && createdAt.length() >= 10) createdAt10 = createdAt.substring(0, 10);

                        String uid = user.get("id");
                        String uname = user.get("name");
                        String ubirth = user.get("birth");
                        String urole = user.get("role");

                        boolean isHcp = "HCP".equals(urole);
                %>
                <tr class="hover:bg-gray-50/50 transition">
                    <td class="px-6 py-4 font-medium text-gray-900"><%= escHtml(uid) %></td>
                    <td class="px-6 py-4 text-gray-700"><%= escHtml(uname) %></td>
                    <td class="px-6 py-4 text-gray-500 text-sm">
                        <%= (ubirth != null && !ubirth.trim().isEmpty()) ? escHtml(ubirth) : "-" %>
                    </td>
                    <td class="px-6 py-4 text-gray-500 text-sm"><%= escHtml(createdAt10) %></td>
                    <td class="px-6 py-4 text-center">
                        <span class="px-3 py-1 rounded-full text-[11px] font-bold <%= isHcp ? "bg-blue-100 text-blue-600" : "bg-gray-100 text-gray-600" %>">
                            <%= escHtml(urole) %>
                        </span>
                    </td>
                    <td class="px-6 py-4 text-center">
                        <!-- ✅ JS에 문자열 직접 주입하지 말고 data-*로 전달 (attribute escape) -->
                        <select data-uid="<%= escAttr(uid) %>"
                                onchange="updateRole(this.dataset.uid, this.value)"
                                class="bg-gray-50 border border-gray-200 text-gray-700 text-xs rounded-lg focus:ring-blue-500 focus:border-blue-500 p-1.5 outline-none cursor-pointer">
                            <option value="USER" <%= "USER".equals(urole) ? "selected" : "" %>>USER</option>
                            <option value="HCP"  <%= "HCP".equals(urole)  ? "selected" : "" %>>HCP (의료진)</option>
                        </select>
                    </td>
                </tr>
                <% } %>
            </tbody>
        </table>
    </div>
</div>

<script>
    lucide.createIcons();

    function updateRole(userId, newRole) {
        // userId는 data-uid에서 가져온 값(HTML attribute escape 처리됨)
        if (confirm(userId + "님의 권한을 " + newRole + "(으)로 변경하시겠습니까?")) {
            const form = document.createElement('form');
            form.method = 'POST';
            form.action = 'updateRoleAction.jsp';

            const idInput = document.createElement('input');
            idInput.type = 'hidden';
            idInput.name = 'targetId';
            idInput.value = userId;

            const roleInput = document.createElement('input');
            roleInput.type = 'hidden';
            roleInput.name = 'newRole';
            roleInput.value = newRole;

            form.appendChild(idInput);
            form.appendChild(roleInput);
            document.body.appendChild(form);
            form.submit();
        } else {
            location.reload();
        }
    }
</script>
</body>
</html>

