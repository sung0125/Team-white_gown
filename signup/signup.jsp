<%@ page language="java" contentType="text/html; charset=UTF-8" pageEncoding="UTF-8"%>
<%@ page import="java.sql.*" %>
<%@ page import="javax.naming.*" %>
<%@ page import="javax.sql.*" %>
<%@ page import="org.mindrot.jbcrypt.BCrypt" %>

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

    // 아이디: 영문/숫자만, 4~20
    private static boolean isValidId(String id) {
        if (id == null) return false;
        id = id.trim();
        return id.matches("^[A-Za-z0-9]{4,20}$");
    }

    // 비밀번호: 8~72, 공백 금지, 영문+숫자+특수문자 각 1개 이상
    private static boolean isValidPwd(String pwd) {
        if (pwd == null) return false;
        int len = pwd.length();
        if (len < 8 || len > 72) return false;
        if (pwd.matches(".*\\s+.*")) return false;

        boolean hasLetter = pwd.matches(".*[A-Za-z].*");
        boolean hasDigit  = pwd.matches(".*[0-9].*");
        boolean hasSpecial = pwd.matches(".*[^A-Za-z0-9\\s].*");

        return hasLetter && hasDigit && hasSpecial;
    }
%>

<%
    request.setCharacterEncoding("UTF-8");
    String cp = request.getContextPath();

    String method = request.getMethod();
    String msg = null;

    // 입력값(실패 시 재표시 용)
    String vId = "";
    String vName = "";
    String vEmail = "";
    String vPhone = "";
    String vAddress = "";
    String vBirth = ""; // yyyy-mm-dd
    boolean vAgree = false;

    if ("POST".equalsIgnoreCase(method)) {
        String id = request.getParameter("id");
        String pwd = request.getParameter("pwd");
        String name = request.getParameter("name");
        String email = request.getParameter("email");
        String phone = request.getParameter("phone");
        String address = request.getParameter("address");
        String birth = request.getParameter("birth");
        String agreePrivacy = request.getParameter("agreePrivacy"); // "on" or null

        // 재표시 값 저장
        vId = (id != null) ? id.trim() : "";
        vName = (name != null) ? name.trim() : "";
        vEmail = (email != null) ? email.trim() : "";
        vPhone = (phone != null) ? phone.trim() : "";
        vAddress = (address != null) ? address.trim() : "";
        vBirth = (birth != null) ? birth.trim() : "";
        vAgree = (agreePrivacy != null);

        // 1) 개인정보 처리방침 동의 필수
        if (!vAgree) {
            msg = "개인정보 처리방침 동의는 필수입니다.";
        }

        // 2) 필수값 체크
        if (msg == null) {
            if (id == null || pwd == null || name == null || email == null || phone == null || address == null || birth == null ||
                vId.isEmpty() || pwd.trim().isEmpty() || vName.isEmpty() || vEmail.isEmpty() || vPhone.isEmpty() || vAddress.isEmpty() || vBirth.isEmpty()) {
                msg = "필수 항목을 모두 입력해 주세요.";
            }
        }

        // 3) 아이디/비번 정책 체크
        if (msg == null) {
            if (!isValidId(vId)) {
                msg = "아이디는 영문/숫자만 사용하며 4~20자여야 합니다.";
            } else if (!isValidPwd(pwd)) {
                msg = "비밀번호는 8~72자이며 공백 없이 영문+숫자+특수문자를 각각 1개 이상 포함해야 합니다.";
            }
        }

        // 4) birth 포맷 체크 (yyyy-mm-dd)
        java.sql.Date birthDate = null;
        if (msg == null) {
            try {
                birthDate = java.sql.Date.valueOf(vBirth); // 형식 틀리면 예외
            } catch (Exception ex) {
                msg = "생년월일 형식이 올바르지 않습니다.";
            }
        }

        // 5) DB 처리
        if (msg == null) {
            DataSource ds = null;
            try {
                ds = (DataSource) new InitialContext().lookup("java:comp/env/jdbc/HospitalDB");
            } catch (Exception e) {
                getServletContext().log("[signup.jsp] JNDI lookup error", e);
            }

            if (ds == null) {
                msg = "서버 설정 오류가 발생했습니다.";
            } else {
                try (Connection conn = ds.getConnection()) {

                    // ID 중복
                    String checkIdSql = "SELECT 1 FROM users WHERE id = ?";
                    try (PreparedStatement ps = conn.prepareStatement(checkIdSql)) {
                        ps.setString(1, vId);
                        try (ResultSet rs = ps.executeQuery()) {
                            if (rs.next()) msg = "이미 사용 중인 ID입니다.";
                        }
                    }

                    // email 중복
                    if (msg == null) {
                        String checkEmailSql = "SELECT 1 FROM users WHERE email = ?";
                        try (PreparedStatement ps = conn.prepareStatement(checkEmailSql)) {
                            ps.setString(1, vEmail);
                            try (ResultSet rs = ps.executeQuery()) {
                                if (rs.next()) msg = "이미 사용 중인 이메일입니다.";
                            }
                        }
                    }

                    // phone 중복
                    if (msg == null) {
                        String checkPhoneSql = "SELECT 1 FROM users WHERE phone = ?";
                        try (PreparedStatement ps = conn.prepareStatement(checkPhoneSql)) {
                            ps.setString(1, vPhone);
                            try (ResultSet rs = ps.executeQuery()) {
                                if (rs.next()) msg = "이미 사용 중인 전화번호입니다.";
                            }
                        }
                    }

                    if (msg == null) {
                        String hashed = BCrypt.hashpw(pwd, BCrypt.gensalt(12));
                        String insertSql = "INSERT INTO users (id, pwd, name, birth, phone, email, address, role) VALUES (?, ?, ?, ?, ?, ?, ?, 'USER')";
                        try (PreparedStatement ps = conn.prepareStatement(insertSql)) {
                            ps.setString(1, vId);
                            ps.setString(2, hashed);
                            ps.setString(3, vName);
                            ps.setDate(4, birthDate);
                            ps.setString(5, vPhone);
                            ps.setString(6, vEmail);
                            ps.setString(7, vAddress);

                            int rows = ps.executeUpdate();
                            if (rows > 0) {
                                out.println("<script>alert('회원가입이 완료되었습니다.'); location.href='" + cp + "/login/login.jsp';</script>");
                                return;
                            } else {
                                msg = "회원가입 처리에 실패했습니다.";
                            }
                        }
                    }

                } catch (SQLIntegrityConstraintViolationException dup) {
                    getServletContext().log("[signup.jsp] duplicate constraint", dup);
                    msg = "이미 사용 중인 정보가 있습니다(아이디/이메일/전화번호).";
                } catch (Exception e) {
                    getServletContext().log("[signup.jsp] DB error", e);
                    msg = "서버 오류가 발생했습니다.";
                }
            }
        }
    }
%>

<!DOCTYPE html>
<html lang="ko">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>회원가입 - SKS 병원</title>
    <style>
        @import url('https://cdn.jsdelivr.net/gh/orioncactus/pretendard/dist/web/static/pretendard.css');

        :root{
            --primary:#2e6ee1;
            --bg:#f1f4f9;
            --card:#ffffff;
            --text:#1e293b;
            --sub:#64748b;
            --border:#e2e8f0;
            --danger:#ef4444;
        }

        *{ box-sizing:border-box; -webkit-font-smoothing:antialiased; }
        body{ margin:0; font-family:'Pretendard', sans-serif; background:var(--bg); color:var(--text); }

        .header{
            background:#fff;
            border-bottom:1px solid var(--border);
            padding:15px 5%;
            display:flex;
            justify-content:space-between;
            align-items:center;
        }
        .logo-container{ display:flex; align-items:center; gap:12px; text-decoration:none; }
        .logo-symbol{
            width:36px; height:36px; background:var(--primary); color:#fff; border-radius:8px;
            display:flex; align-items:center; justify-content:center; font-weight:900; font-size:20px;
        }
        .logo-text{ font-size:22px; font-weight:800; color:#202429; letter-spacing:-0.5px; }

        .header-link{
            font-size:14px; font-weight:700; color:var(--sub); text-decoration:none;
            padding:10px 14px; border:1px solid var(--border); border-radius:10px; background:#fff; transition:.2s;
        }
        .header-link:hover{ border-color:var(--primary); color:var(--primary); }

        .wrap{
            width:90%; max-width:650px; margin:40px auto 70px;
            background:var(--card); border:1px solid var(--border);
            border-radius:20px; padding:40px; box-shadow:0 4px 20px rgba(0,0,0,0.03);
        }

        h1{ margin:0 0 18px 0; font-size:22px; font-weight:900; text-align:center; }

        .hint{
            margin:0 auto 18px; padding:14px 16px; border-radius:14px;
            background:#eef4ff; border:1px solid #dbeafe; color:#1d4ed8; font-size:13px; line-height:1.6;
        }
        .err{
            margin:0 auto 18px; padding:12px 14px; border-radius:14px;
            background:#fff5f5; border:1px solid #fecaca; color:#b91c1c; font-size:14px; font-weight:800;
        }

        .form-group{ margin-bottom:18px; }
        label{ display:block; font-size:14px; font-weight:800; color:var(--sub); margin-bottom:8px; }
        input{
            width:100%; padding:12px 14px; border:1px solid var(--border); border-radius:12px;
            font-size:15px; outline:none; transition:.2s; background:#fff;
        }
        input:focus{
            border-color:var(--primary);
            box-shadow:0 0 0 4px rgba(46,110,225,0.12);
        }

        .checkbox-group{
            display:flex; align-items:center; gap:10px;
            margin-top:6px; padding:12px 14px;
            border:1px solid var(--border); border-radius:12px; background:#f8fafc;
        }
        .checkbox-group input[type="checkbox"]{ width:18px; height:18px; margin:0; }
        .checkbox-group label{ margin:0; font-size:14px; color:var(--text); font-weight:800; cursor:pointer; }

        .privacy-box{
            margin-top:10px; padding:14px 16px; border-radius:14px;
            border:1px solid var(--border); background:#fff; color:var(--sub);
            font-size:12.5px; line-height:1.6;
        }

        .btn-row{ display:flex; justify-content:flex-end; margin-top:22px; }
        .btn{
            padding:12px 18px; border:none; border-radius:12px;
            background:var(--primary); color:#fff; font-size:15px; font-weight:900;
            cursor:pointer; transition:.2s;
        }
        .btn:hover{ transform:translateY(-1px); }

        @media (max-width: 560px){ .wrap{ padding:28px; } }
    </style>
</head>
<body>

<header class="header">
    <a href="<%= cp %>/index.jsp" class="logo-container">
        <div class="logo-symbol">S</div>
        <div class="logo-text">SKS 병원</div>
    </a>
    <a class="header-link" href="<%= cp %>/login/login.jsp">로그인</a>
</header>

<main class="wrap">
    <h1>회원가입</h1>

    <div class="hint">
        • 아이디: <b>영문/숫자</b>만, <b>4~20자</b><br>
        • 비밀번호: <b>8~72자</b>, 공백 금지, <b>영문+숫자+특수문자</b> 각각 1개 이상<br>
        • 개인정보 처리방침 동의는 필수입니다.
    </div>

    <% if (msg != null) { %>
        <div class="err"><%= escHtml(msg) %></div>
    <% } %>

    <form method="POST" action="signup.jsp" autocomplete="off">
        <div class="form-group">
            <label>아이디</label>
            <input type="text" name="id" required maxlength="20" placeholder="영문/숫자 4~20자"
                   value="<%= escHtml(vId) %>">
        </div>

        <div class="form-group">
            <label>비밀번호</label>
            <input type="password" name="pwd" required placeholder="영문+숫자+특수문자 조합(8~72자)">
        </div>

        <div class="form-group">
            <label>이름</label>
            <input type="text" name="name" required maxlength="20" placeholder="이름"
                   value="<%= escHtml(vName) %>">
        </div>

        <div class="form-group">
            <label>생년월일</label>
            <input type="date" name="birth" required value="<%= escHtml(vBirth) %>">
        </div>

        <div class="form-group">
            <label>이메일</label>
            <input type="email" name="email" required maxlength="100" placeholder="example@sks.com"
                   value="<%= escHtml(vEmail) %>">
        </div>

        <div class="form-group">
            <label>전화번호</label>
            <input type="text" name="phone" required maxlength="20" placeholder="010-0000-0000"
                   value="<%= escHtml(vPhone) %>">
        </div>

        <div class="form-group">
            <label>주소</label>
            <input type="text" name="address" required maxlength="255" placeholder="주소"
                   value="<%= escHtml(vAddress) %>">
        </div>

        <div class="form-group">
            <div class="checkbox-group">
                <input type="checkbox" name="agreePrivacy" id="agreePrivacy" required <%= (vAgree ? "checked" : "") %>>
                <label for="agreePrivacy">개인정보 처리방침 동의*</label>
            </div>

            <div class="privacy-box">
                (요약) 회원가입을 위해 아이디/비밀번호(암호화 저장), 이름, 생년월일, 이메일, 전화번호, 주소를 수집·이용합니다.<br>
                목적: 회원 식별, 서비스 제공, 본인확인, 공지/연락<br>
                보관: 회원 탈퇴 시 또는 관련 법령에 따른 보관기간까지<br>
                동의 거부 시 회원가입이 제한됩니다.
            </div>
        </div>

        <div class="btn-row">
            <button type="submit" class="btn">가입하기</button>
        </div>
    </form>
</main>

</body>
</html>

