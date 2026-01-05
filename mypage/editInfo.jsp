<%@ page language="java" contentType="text/html; charset=UTF-8" pageEncoding="UTF-8"%>
<%@ page import="java.sql.*, java.util.*" %>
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
    if (sessionId == null || sessionId.equals("null") || sessionId.trim().isEmpty()) {
        response.sendRedirect(cp + "/login/login.jsp");
        return;
    }

    // ===== 화면 표시용 변수 =====
    String errMsg = request.getParameter("err");

    String userId = sessionId;
    String name = "";
    String email = "";
    String phone = "";
    String birth = "";
    String address = "";

    // ===== JNDI =====
    DataSource ds = null;
    try {
        ds = (DataSource) new InitialContext().lookup("java:comp/env/jdbc/HospitalDB");
    } catch (Exception e) {
        getServletContext().log("[editInfo.jsp] JNDI lookup error", e);
    }

    if (ds == null) {
        out.println("<script>alert('서버 설정 오류가 발생했습니다.'); location.href='" + escJs(cp) + "/mypage/mypage.jsp';</script>");
        return;
    }

    // ===== DB 조회 =====
    try (Connection conn = ds.getConnection()) {
        String sql = "SELECT name, email, phone, birth, address FROM users WHERE id = ?";
        try (PreparedStatement pstmt = conn.prepareStatement(sql)) {
            pstmt.setString(1, sessionId);
            try (ResultSet rs = pstmt.executeQuery()) {
                if (rs.next()) {
                    name = rs.getString("name");
                    email = rs.getString("email");
                    phone = rs.getString("phone");
                    birth = rs.getString("birth");
                    address = rs.getString("address");
                }
            }
        }
    } catch (Exception e) {
        getServletContext().log("[editInfo.jsp] DB error", e);
        out.println("<script>alert('서버 오류가 발생했습니다.'); location.href='" + escJs(cp) + "/mypage/mypage.jsp';</script>");
        return;
    }
%>

<!DOCTYPE html>
<html lang="ko">
<head>
    <meta charset="UTF-8">
    <!-- ✅ 반응형/스케일 고정(PC/모바일 모두 "커보이는" 문제 완화) -->
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>내 정보 관리 - SKS 병원</title>
    <style>
        @import url('https://cdn.jsdelivr.net/gh/orioncactus/pretendard/dist/web/static/pretendard.css');

        :root {
            --primary-blue: #2e6ee1;
            --bg-body: #f1f4f9;
            --text-main: #1e293b;
            --text-sub: #64748b;
            --border: #e2e8f0;

            /* ✅ "너무 커보임" 방지용 스케일(원래 디자인이 작았던 느낌) */
            --base-font: 14px;
            --radius-card: 16px;
            --radius-input: 10px;
        }

        * { box-sizing: border-box; -webkit-font-smoothing: antialiased; }
        body {
            margin: 0;
            font-family: 'Pretendard', sans-serif;
            background: var(--bg-body);
            color: var(--text-main);
            padding-bottom: 40px;
            font-size: var(--base-font);
        }

        /* ✅ 헤더: 세로/폰트 크기 살짝 축소 */
        .header {
            background: #fff;
            padding: 12px 5%;
            border-bottom: 1px solid var(--border);
            display: flex;
            align-items: center;
            margin-bottom: 28px;
        }
        .logo-container { display: flex; align-items: center; gap: 10px; text-decoration: none; }
        .logo-symbol {
            width: 34px; height: 34px;
            background: var(--primary-blue);
            color: #fff;
            border-radius: 8px;
            display: flex; align-items: center; justify-content: center;
            font-weight: 900;
            font-size: 18px;
        }
        .logo-text {
            font-size: 20px;
            font-weight: 800;
            color: #202429;
            letter-spacing: -0.5px;
        }

        /* ✅ 카드 크기/패딩 줄여서 "과하게 큼" 방지 */
        .edit-wrapper {
            width: 90%;
            max-width: 520px;   /* 핵심: 650 -> 520으로 축소 */
            margin: 0 auto;
            background: #fff;
            border-radius: var(--radius-card);
            border: 1px solid var(--border);
            padding: 28px;      /* 40 -> 28 */
            box-shadow: 0 4px 18px rgba(0,0,0,0.03);
        }

        h2 {
            font-size: 19px;    /* 22 -> 19 */
            font-weight: 850;
            margin: 0 0 20px 0;
            text-align: center;
            letter-spacing: -0.2px;
        }

        .form-section { margin-bottom: 22px; } /* 30 -> 22 */
        .section-title {
            font-size: 13px;    /* 15 -> 13 */
            font-weight: 800;
            color: var(--primary-blue);
            margin-bottom: 12px;
            display: block;
            border-bottom: 2px solid var(--bg-body);
            padding-bottom: 6px;
        }

        .form-group { margin-bottom: 14px; } /* 20 -> 14 */
        label {
            display: block;
            font-size: 13px;
            font-weight: 800;
            margin-bottom: 7px;
            color: var(--text-sub);
        }

        .input-box {
            width: 100%;
            padding: 10px 12px; /* 12 15 -> 10 12 */
            border: 1px solid var(--border);
            border-radius: var(--radius-input);
            font-size: 14px;
            transition: 0.2s;
            background: #fff;
        }
        .input-box:focus:not(.readonly-box) {
            border-color: var(--primary-blue);
            outline: none;
            box-shadow: 0 0 0 3px rgba(46, 110, 225, 0.10);
        }

        .readonly-box {
            background-color: #f8fafc;
            color: #94a3b8;
            cursor: not-allowed;
            border-color: #e2e8f0;
        }

        /* ✅ 버튼도 살짝 작게 */
        .btn-group { display: flex; gap: 12px; margin-top: 26px; } /* 40 -> 26 */
        .btn {
            flex: 1;
            padding: 12px;
            border-radius: 12px;
            font-size: 14px;
            font-weight: 800;
            cursor: pointer;
            border: none;
            transition: 0.2s;
            text-align: center;
            text-decoration: none;
        }
        .btn-submit { background: var(--primary-blue); color: #fff; }
        .btn-cancel { background: #f1f5f9; color: var(--text-sub); }

        .btn-pwd-small {
            background: #fff;
            color: var(--primary-blue);
            border: 1px solid var(--primary-blue);
            padding: 6px 12px;
            font-size: 12px;
            font-weight: 800;
            border-radius: 8px;
            cursor: pointer;
            transition: 0.2s;
            display: inline-block;
        }
        .btn-pwd-small:hover { background: var(--primary-blue); color: #fff; }

        #pwdModal {
            display: none;
            position: fixed; top: 0; left: 0;
            width: 100%; height: 100%;
            background: rgba(0,0,0,0.5);
            z-index: 1000;
            justify-content: center;
            align-items: center;
            padding: 16px;
        }
        .modal-content {
            background: #fff;
            padding: 22px;
            border-radius: 16px;
            width: 340px; /* 350 -> 340 */
            box-shadow: 0 10px 25px rgba(0,0,0,0.12);
        }

        .errbox {
            background: #fff5f5;
            border: 1px solid #fecaca;
            color: #b91c1c;
            padding: 10px 12px;
            border-radius: 12px;
            font-size: 13px;
            font-weight: 800;
            margin-bottom: 14px;
        }

        /* 모바일에서 더 작아 보이게 */
        @media (max-width: 480px) {
            .edit-wrapper { padding: 22px; max-width: 420px; }
            .modal-content { width: 100%; max-width: 340px; }
        }
    </style>
</head>

<body>

<header class="header">
    <a href="<%= escAttr(cp) %>/index.jsp" class="logo-container">
        <div class="logo-symbol">S</div>
        <div class="logo-text">SKS 병원</div>
    </a>
</header>

<div class="edit-wrapper">
    <h2>내 정보 관리</h2>

    <% if (errMsg != null && !errMsg.isEmpty()) { %>
        <div class="errbox"><%= escHtml(errMsg) %></div>
    <% } %>

    <form action="updateAction.jsp" method="post">
        <input type="hidden" name="mode" value="info">

        <div class="form-section">
            <span class="section-title">계정 정보</span>

            <div class="form-group">
                <label>아이디</label>
                <input type="text" class="input-box readonly-box" value="<%= escAttr(userId) %>" readonly>
            </div>

            <div class="form-group">
                <label>비밀번호</label>
                <button type="button" class="btn-pwd-small" onclick="openModal()">비밀번호 변경</button>
            </div>

            <div class="form-group">
                <label>이름</label>
                <input type="text" class="input-box readonly-box" value="<%= escAttr(name) %>" readonly>
            </div>
        </div>

        <div class="form-section">
            <span class="section-title">수정 가능 정보</span>

            <div class="form-group">
                <label>이메일</label>
                <input type="email" name="email" class="input-box" value="<%= escAttr(email) %>" required>
            </div>

            <div class="form-group">
                <label>주소</label>
                <input type="text" name="address" class="input-box" value="<%= escAttr(address) %>" required>
            </div>
        </div>

        <div class="form-section">
            <span class="section-title">기타 정보 (수정 불가)</span>

            <div class="form-group">
                <label>연락처</label>
                <input type="tel" class="input-box readonly-box" value="<%= escAttr(phone) %>" readonly>
            </div>

            <div class="form-group">
                <label>생년월일</label>
                <input type="date" class="input-box readonly-box" value="<%= escAttr(birth) %>" readonly>
            </div>
        </div>

        <div class="btn-group">
            <a href="mypage.jsp" class="btn btn-cancel">취소</a>
            <button type="submit" class="btn btn-submit">정보 수정 완료</button>
        </div>
    </form>
</div>

<div id="pwdModal">
    <div class="modal-content">
        <h3 style="margin-top:0; font-size:16px; font-weight:900;">비밀번호 변경</h3>
        <form action="updateAction.jsp" method="post">
            <input type="hidden" name="mode" value="password">

            <div class="form-group">
                <label>현재 비밀번호</label>
                <input type="password" name="current_pwd" class="input-box" required>
            </div>

            <div class="form-group">
                <label>새 비밀번호</label>
                <input type="password" name="new_pwd" class="input-box" required>
            </div>

            <div class="btn-group" style="margin-top:14px;">
                <button type="button" class="btn btn-cancel" onclick="closeModal()">취소</button>
                <button type="submit" class="btn btn-submit">변경 적용</button>
            </div>
        </form>
    </div>
</div>

<script>
    function openModal() { document.getElementById('pwdModal').style.display = 'flex'; }
    function closeModal() { document.getElementById('pwdModal').style.display = 'none'; }
    window.onclick = function(event) {
        if (event.target == document.getElementById('pwdModal')) { closeModal(); }
    }
</script>

</body>
</html>

