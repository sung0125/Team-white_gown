<%@ page contentType="text/html;charset=UTF-8" language="java" %>
<%@ page import="java.sql.*" %>
<%@ page import="java.util.*" %>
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
%>

<%
    request.setCharacterEncoding("UTF-8");
    String cp = request.getContextPath();

    // ===== POST: 로그인 처리 =====
    if ("POST".equalsIgnoreCase(request.getMethod())) {
        String id = request.getParameter("id");
        String pwd = request.getParameter("pwd");

        getServletContext().log("[login.jsp] POST received id=" + id + " pwd_len=" + (pwd==null?-1:pwd.length()));

        final String MSG_INVALID = "아이디 또는 비밀번호가 일치하지 않습니다.";
        final String MSG_LOCKED  = "로그인 시도가 너무 많습니다. 10초 후 다시 시도하세요.";
        final int MAX_FAIL = 5;
        final int LOCK_SECONDS = 10;

        if (id == null || pwd == null || id.trim().isEmpty() || pwd.trim().isEmpty()) {
            session.setAttribute("login_msg", MSG_INVALID);
            response.sendRedirect("login.jsp");
            return;
        }

        DataSource ds = null;
        try {
            ds = (DataSource) new InitialContext().lookup("java:comp/env/jdbc/HospitalDB");
        } catch (Exception e) {
            getServletContext().log("[login.jsp] JNDI lookup error", e);
        }

        if (ds == null) {
            session.setAttribute("login_msg", "서버 설정 오류가 발생했습니다.");
            response.sendRedirect("login.jsp");
            return;
        }

        String trimmedId = id.trim();

        Connection conn = null;
        try {
            conn = ds.getConnection();
            conn.setAutoCommit(false);

            // ✅ 잠금 판단을 DB NOW() 기준으로만 계산(서버 시간 차이로 인한 오판 방지)
            String sql =
                "SELECT id, name, role, pwd, IFNULL(fail_count,0) AS fail_count, last_fail_time, locked_until, " +
                "       CASE WHEN locked_until IS NOT NULL AND locked_until > NOW() THEN 1 ELSE 0 END AS is_locked, " +
                "       CASE WHEN locked_until IS NULL THEN NULL " +
                "            ELSE GREATEST(TIMESTAMPDIFF(SECOND, NOW(), locked_until), 0) END AS lock_remain " +
                "FROM users WHERE id = ? FOR UPDATE";

            try (PreparedStatement pstmt = conn.prepareStatement(sql)) {
                pstmt.setString(1, trimmedId);

                try (ResultSet rs = pstmt.executeQuery()) {

                    // 계정 없으면 메시지 통일
                    if (!rs.next()) {
                        conn.commit();
                        session.setAttribute("login_msg", MSG_INVALID);
                        response.sendRedirect("login.jsp");
                        return;
                    }

                    String dbId   = rs.getString("id");
                    String dbName = rs.getString("name");
                    String dbRole = rs.getString("role");
                    String dbPwd  = rs.getString("pwd");
                    int failCount = rs.getInt("fail_count");
                    Timestamp lockedUntil = rs.getTimestamp("locked_until");
                    int isLocked = rs.getInt("is_locked"); // 1이면 잠금중(=DB NOW 기준)

                    // ✅ FIX: MariaDB JDBC는 lock_remain을 Long 등으로 반환할 수 있음 -> Number로 받아 처리
                    Number lockRemainNum = (Number) rs.getObject("lock_remain"); // NULL 가능
                    Integer lockRemain = (lockRemainNum == null ? null : lockRemainNum.intValue());

                    // 1) 잠금 중이면 -> 시도 막기 (DB 값 변경 X)
                    if (isLocked == 1) {
                        getServletContext().log("[login.jsp] locked_until active for id=" + dbId +
                                " remain=" + (lockRemain == null ? "null" : lockRemain));
                        conn.commit();
                        session.setAttribute("login_msg", MSG_LOCKED);
                        response.sendRedirect("login.jsp");
                        return;
                    }

                    // 2) 잠금 만료 상태(locked_until 과거)라면 DB를 정리(다음 시도부터 깔끔)
                    if (lockedUntil != null) {
                        try (PreparedStatement resetPs = conn.prepareStatement(
                                "UPDATE users SET fail_count=0, last_fail_time=NULL, locked_until=NULL WHERE id=?"
                        )) {
                            resetPs.setString(1, dbId);
                            resetPs.executeUpdate();
                        }
                        failCount = 0;
                        lockedUntil = null;
                    }

                    // 3) 비밀번호 검증
                    boolean ok = false;
                    if (dbPwd != null) {
                        if (dbPwd.startsWith("$2")) {
                            try { ok = BCrypt.checkpw(pwd, dbPwd); }
                            catch (Exception ex) {
                                getServletContext().log("[login.jsp] BCrypt check error", ex);
                                ok = false;
                            }
                        } else {
                            // (임시 호환) 평문 남아있으면 비교
                            ok = dbPwd.equals(pwd);
                        }
                    }

                    if (ok) {
                        // 성공: 실패정보 초기화 + 세션
                        try (PreparedStatement ups = conn.prepareStatement(
                                "UPDATE users SET fail_count=0, last_fail_time=NULL, locked_until=NULL WHERE id=?"
                        )) {
                            ups.setString(1, dbId);
                            ups.executeUpdate();
                        }

                        Map<String, Object> userMap = new HashMap<>();
                        userMap.put("id", dbId);
                        userMap.put("name", dbName);
                        userMap.put("role", dbRole);
                        session.setAttribute("sks_current_user", userMap);

                        session.removeAttribute("login_msg");
                        conn.commit();

                        response.sendRedirect(cp + "/index.jsp");
                        return;

                    } else {
                        // 실패: 카운트 증가
                        int newFail = failCount + 1;

                        if (newFail >= MAX_FAIL) {
                            // ✅ 5번째(임계치)에서 locked_until 설정
                            try (PreparedStatement ups = conn.prepareStatement(
                                    "UPDATE users " +
                                    "SET fail_count=?, last_fail_time=NOW(), " +
                                    "    locked_until=DATE_ADD(NOW(), INTERVAL ? SECOND) " +
                                    "WHERE id=?"
                            )) {
                                ups.setInt(1, newFail);
                                ups.setInt(2, LOCK_SECONDS);
                                ups.setString(3, dbId);
                                ups.executeUpdate();
                            }
                            conn.commit();
                            session.setAttribute("login_msg", MSG_LOCKED);
                            response.sendRedirect("login.jsp");
                            return;
                        } else {
                            // 임계치 미만이면 locked_until은 NULL 유지
                            try (PreparedStatement ups = conn.prepareStatement(
                                    "UPDATE users SET fail_count=?, last_fail_time=NOW(), locked_until=NULL WHERE id=?"
                            )) {
                                ups.setInt(1, newFail);
                                ups.setString(2, dbId);
                                ups.executeUpdate();
                            }
                            conn.commit();
                            session.setAttribute("login_msg", MSG_INVALID);
                            response.sendRedirect("login.jsp");
                            return;
                        }
                    }
                }
            }

        } catch (Exception e) {
            try { if (conn != null) conn.rollback(); } catch (Exception ignore) {}
            getServletContext().log("[login.jsp] DB error", e);
            session.setAttribute("login_msg", "서버 오류가 발생했습니다.");
            response.sendRedirect("login.jsp");
            return;
        } finally {
            try { if (conn != null) conn.close(); } catch (Exception ignore) {}
        }
    }

    // ===== GET: 메시지 표시(1회성) =====
    String loginMsg = (String) session.getAttribute("login_msg");
    if (loginMsg != null) session.removeAttribute("login_msg");
%>

<!DOCTYPE html>
<html lang="ko">
<head>
    <meta charset="UTF-8" />
    <meta name="viewport" content="width=device-width, initial-scale=1.0" />
    <title>SKS 병원 - 로그인</title>

    <style>
        @import url('https://cdn.jsdelivr.net/gh/orioncactus/pretendard/dist/web/static/pretendard.css');

        :root{
            --bg:#eef2f7;
            --card:#ffffff;
            --text:#1f2937;
            --muted:#6b7280;
            --line:#e5e7eb;
            --blue:#2e6ee1;
            --blue2:#2557cc;
            --danger:#b91c1c;
        }

        *{ box-sizing:border-box; -webkit-font-smoothing:antialiased; }
        body{
            margin:0;
            font-family:'Pretendard', sans-serif;
            color:var(--text);
            min-height:100vh;
            display:flex;
            align-items:center;
            justify-content:center;
            padding:24px;
            background:
                radial-gradient(900px 400px at 20% 15%, rgba(46,110,225,0.10), transparent 60%),
                radial-gradient(700px 350px at 85% 25%, rgba(16,185,129,0.08), transparent 60%),
                radial-gradient(900px 450px at 60% 95%, rgba(245,158,11,0.08), transparent 55%),
                linear-gradient(180deg, #f7f9fc 0%, var(--bg) 100%);
        }

        .card{
            width:100%;
            max-width:440px;            /* ✅ 크기 핵심 */
            background:var(--card);
            border:1px solid var(--line);
            border-radius:14px;
            box-shadow: 0 18px 40px rgba(17,24,39,0.12);
            padding:26px 26px 22px;
            position:relative;
        }

        .title{
            text-align:center;
            font-size:22px;
            font-weight:900;
            margin:4px 0 12px;
            letter-spacing:-0.5px;
        }

        .msg{
            text-align:left;
            color:var(--danger);
            font-size:13px;
            font-weight:700;
            margin:0 0 12px;
            padding-left:2px;
        }

        .field{ margin:12px 0; }

        .input{
            width:100%;
            height:44px;
            border-radius:999px;
            border:1px solid #d1d5db;
            padding:0 16px;
            font-size:14px;
            outline:none;
            background:#fff;
            transition:0.2s;
        }
        .input:focus{
            border-color: rgba(46,110,225,0.55);
            box-shadow: 0 0 0 5px rgba(46,110,225,0.14);
        }
        .placeholder{
            font-size:12px;
            color:#9ca3af;
            font-weight:700;
            margin:0 0 8px 6px;
        }

        .btn{
            width:100%;
            height:46px;
            border:none;
            border-radius:999px;
            background: linear-gradient(180deg, var(--blue) 0%, var(--blue2) 100%);
            color:#fff;
            font-weight:900;
            font-size:15px;
            cursor:pointer;
            box-shadow: 0 12px 22px rgba(46,110,225,0.20);
            transition:0.15s;
            margin-top:10px;
        }
        .btn:hover{ filter:brightness(0.98); transform: translateY(-1px); }
        .btn:active{ transform: translateY(0px); }

        .links{
            display:flex;
            justify-content:center;
            gap:38px;
            margin-top:14px;
            font-size:13px;
            font-weight:800;
        }
        .links a{
            color:#2563eb;
            text-decoration:none;
        }
        .links a:hover{ text-decoration:underline; }

        .back{
            margin-top:16px;
            text-align:center;
            font-size:12px;
        }
        .back a{
            color:var(--muted);
            text-decoration:none;
            font-weight:700;
        }
        .back a:hover{ text-decoration:underline; }

        .sparkle{
            position:absolute;
            right:14px;
            bottom:12px;
            width:18px; height:18px;
            opacity:0.35;
            transform: rotate(15deg);
        }
    </style>
</head>

<body>
    <div class="card">
        <div class="title">SKS 병원</div>

        <% if (loginMsg != null) { %>
            <div class="msg"><%= escHtml(loginMsg) %></div>
        <% } %>

        <form method="POST" action="login.jsp" autocomplete="on">
            <div class="field">
                <div class="placeholder">아이디 입력</div>
                <input class="input" type="text" name="id" autocomplete="username" required />
            </div>

            <div class="field">
                <div class="placeholder">비밀번호 입력</div>
                <input class="input" type="password" name="pwd" autocomplete="current-password" required />
            </div>

            <button class="btn" type="submit">로그인</button>

            <div class="links">
                <a href="find-id.jsp">아이디 찾기</a>
                <a href="<%= cp %>/signup/signup.jsp">회원가입</a>
            </div>

            <div class="back">
                <a href="<%= cp %>/index.jsp">메인으로 돌아가기</a>
            </div>
        </form>

        <!-- decorative -->
        <svg class="sparkle" viewBox="0 0 24 24" fill="none">
            <path d="M12 2l1.6 6.2L20 10l-6.4 1.8L12 18l-1.6-6.2L4 10l6.4-1.8L12 2z" fill="#9CA3AF"/>
        </svg>
    </div>
</body>
</html>

