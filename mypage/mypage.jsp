<%@ page contentType="text/html;charset=UTF-8" language="java" %>
<%@ page import="java.util.*" %>
<%@ page import="java.sql.*" %>
<%@ page import="javax.naming.*" %>
<%@ page import="javax.sql.*" %>

<%
    // ✅ 세션 로그인 체크
    // (로그인에서 Map<String,Object>로 넣는 경우가 많아서 Object로 받는 게 안전)
    Map<String, Object> currentUser = null;
    try {
        currentUser = (Map<String, Object>) session.getAttribute("sks_current_user");
    } catch (Exception e) {
        // 세션 타입이 예상과 다르면 로그인으로
        currentUser = null;
    }

    String cp = request.getContextPath();

    if (currentUser == null) {
        response.sendRedirect(cp + "/login/login.jsp");
        return;
    }

    // ✅ 핵심 수정 포인트: userId가 아니라 id 키를 사용
    String findId = (currentUser.get("id") != null) ? String.valueOf(currentUser.get("id")).trim() : "";
    String dbId = findId;

    String dbName = "정보 없음";
    String userRole = (currentUser.get("role") != null) ? String.valueOf(currentUser.get("role")) : "USER";

    // ✅ DB에서 이름 조회 (JNDI DataSource 사용)
    if (!dbId.isEmpty()) {
        Connection conn = null;
        PreparedStatement pstmt = null;
        ResultSet rs = null;

        try {
            InitialContext ic = new InitialContext();
            DataSource ds = (DataSource) ic.lookup("java:comp/env/jdbc/HospitalDB");
            conn = ds.getConnection();

            String sql = "SELECT name FROM users WHERE id = ?";
            pstmt = conn.prepareStatement(sql);
            pstmt.setString(1, dbId);

            rs = pstmt.executeQuery();
            if (rs.next()) {
                String name = rs.getString("name");
                if (name != null && !name.trim().isEmpty()) {
                    dbName = name.trim();
                }
            }
        } catch (Exception e) {
            // 화면 노출 금지 (서버 로그만)
            getServletContext().log("[mypage.jsp] name query error", e);
            dbName = "정보 없음";
        } finally {
            try { if (rs != null) rs.close(); } catch (Exception ignore) {}
            try { if (pstmt != null) pstmt.close(); } catch (Exception ignore) {}
            try { if (conn != null) conn.close(); } catch (Exception ignore) {}
        }
    }
%>

<!DOCTYPE html>
<html lang="ko">
<head>
    <meta charset="UTF-8">
    <title>마이페이지 - SKS 병원</title>
    <style>
        @import url('https://cdn.jsdelivr.net/gh/orioncactus/pretendard/dist/web/static/pretendard.css');

        :root {
            --primary-blue: #2e6ee1;
            --bg-body: #f1f4f9;
            --text-main: #1e293b;
            --text-sub: #64748b;
            --border: #e2e8f0;
            --danger: #ef4444;
        }

        body { margin: 0; font-family: 'Pretendard'; background: var(--bg-body); color: var(--text-main); }

        .header {
            background: #fff;
            padding: 15px 5%;
            border-bottom: 1px solid var(--border);
            display: flex;
            align-items: center;
        }
        .logo-container { display: flex; align-items: center; gap: 12px; text-decoration: none; }
        .logo-symbol {
            width: 36px; height: 36px;
            background: var(--primary-blue);
            color: #fff;
            border-radius: 8px;
            display: flex;
            align-items: center;
            justify-content: center;
            font-weight: 900;
            font-size: 20px;
        }
        .logo-text {
            font-size: 22px;
            font-weight: 800;
            color: #202429;
            letter-spacing: -0.5px;
        }

        .container { width: 90%; max-width: 1000px; margin: 50px auto; display: flex; gap: 30px; }

        .sidebar {
            width: 280px; background: #fff; padding: 45px 25px; border-radius: 20px;
            border: 1px solid var(--border); text-align: center; height: fit-content;
            box-shadow: 0 4px 12px rgba(0,0,0,0.02);
        }
        .avatar-box {
            width: 90px; height: 90px; background: #f0f4ff;
            color: var(--primary-blue); border-radius: 25px; display: flex;
            align-items: center; justify-content: center; font-size: 40px;
            margin: 0 auto 20px; border: 1px solid #e0e7ff;
        }
        .sidebar h2 { margin: 0; font-size: 22px; font-weight: 800; }
        .sidebar p { color: var(--text-sub); font-size: 14px; margin: 8px 0 30px; }
        .btn-home {
            display: block; padding: 12px; background: #f8fafc;
            color: var(--text-main); text-decoration: none; border-radius: 12px;
            font-weight: 700; font-size: 13px; border: 1px solid var(--border); transition: 0.2s;
        }
        .btn-home:hover { background: var(--primary-blue); color: #fff; border-color: var(--primary-blue); }

        .main-content {
            background: #fff; border-radius: 20px;
            border: 1px solid var(--border); overflow: hidden;
            box-shadow: 0 4px 12px rgba(0,0,0,0.02);
        }
        .menu-head {
            padding: 25px 40px; border-bottom: 1px solid #f1f5f9;
            font-size: 19px; font-weight: 800; color: var(--text-main);
        }
        .menu-item {
            display: flex; align-items: center; justify-content: space-between;
            padding: 28px 40px; text-decoration: none; border-bottom: 1px solid #f8fafc;
            transition: 0.3s;
        }
        .menu-item:hover { background: #fdfdff; padding-left: 48px; }

        .menu-title { font-weight: 700; font-size: 17px; display: block; margin-bottom: 4px; }
        .title-edit { color: var(--primary-blue); }
        .title-logout { color: var(--text-sub); }
        .title-delete { color: var(--danger); }

        .menu-desc { font-size: 14px; color: #94a3b8; font-weight: 400; }
        .arrow { color: #cbd5e1; font-size: 18px; transition: 0.2s; }
        .menu-item:hover .arrow { color: var(--primary-blue); transform: translateX(5px); }

        /* 모달 */
        #deleteModal { display: none; position: fixed; top: 0; left: 0; width: 100%; height: 100%;
            background: rgba(0,0,0,0.5); z-index: 1000; justify-content: center; align-items: center; }
        .modal-content { background: #fff; padding: 35px; border-radius: 20px; width: 360px;
            box-shadow: 0 10px 25px rgba(0,0,0,0.15); }
        .input-box { width: 100%; padding: 12px; border: 1px solid var(--border); border-radius: 10px;
            box-sizing: border-box; margin: 15px 0; outline: none; }
        .modal-btn-group { display: flex; gap: 10px; margin-top: 10px; }
        .modal-btn { flex: 1; padding: 12px; border-radius: 10px; font-weight: 700; border: none; cursor: pointer; }
    </style>
</head>
<body>

<header class="header">
    <a href="<%= cp %>/index.jsp" class="logo-container">
        <div class="logo-symbol">S</div>
        <div class="logo-text">SKS 병원</div>
    </a>
</header>

<div class="container">
    <aside class="sidebar">
        <div class="avatar-box">👤</div>
        <h2><%= (dbName != null ? dbName : "정보 없음") %>님</h2>
        <p>아이디: <%= (dbId != null ? dbId : "") %></p>
        <a href="<%= cp %>/index.jsp" class="btn-home">메인페이지로 돌아가기</a>
    </aside>

    <div style="flex: 1; display: flex; flex-direction: column; gap: 25px;">

        <section class="main-content">
            <div class="menu-head">계정 설정</div>

            <a href="<%= cp %>/mypage/editInfo.jsp" class="menu-item">
                <div>
                    <span class="menu-title title-edit">내 정보 관리</span>
                    <span class="menu-desc">회원님의 성함, 연락처, 주소 정보를 안전하게 관리합니다.</span>
                </div>
                <span class="arrow">＞</span>
            </a>

            <a href="<%= cp %>/login/logout.jsp" class="menu-item">
                <div>
                    <span class="menu-title title-logout">로그아웃</span>
                    <span class="menu-desc">현재 기기에서 계정 접속을 안전하게 종료합니다.</span>
                </div>
                <span class="arrow">＞</span>
            </a>

            <a href="javascript:void(0);" onclick="confirmDelete()" class="menu-item" style="border:none">
                <div>
                    <span class="menu-title title-delete">계정 탈퇴</span>
                    <span class="menu-desc">탈퇴 시 모든 예약 기록과 정보가 삭제되며 복구할 수 없습니다.</span>
                </div>
                <span class="arrow">＞</span>
            </a>
        </section>

        <% if ("ADMIN".equals(userRole)) { %>
            <section class="main-content">
                <div class="menu-head">권한 관리</div>
                <a href="<%= cp %>/mypage/userRoleList.jsp" class="menu-item" style="border:none">
                    <div>
                        <span class="menu-title title-edit">사용자 권한 설정</span>
                        <span class="menu-desc">사용자, 의료진의 권한을 부여하고 관리합니다.</span>
                    </div>
                    <span class="arrow">＞</span>
                </a>
            </section>
        <% } %>

        <% if ("HCP".equals(userRole)) { %>
            <section class="main-content">
                <div class="menu-head">의료 관리</div>
                <a href="<%= cp %>/mypage/appointmentList.jsp" class="menu-item">
                    <div>
                        <span class="menu-title title-edit">예약 일정 확인</span>
                        <span class="menu-desc">담당 환자들의 진료 예약 스케줄을 확인합니다.</span>
                    </div>
                    <span class="arrow">＞</span>
                </a>

                <a href="<%= cp %>/mypage/testResultManage.jsp" class="menu-item" style="border:none">
                    <div>
                        <span class="menu-title title-logout">검사 결과 관리</span>
                        <span class="menu-desc">환자들의 검사 결과를 등록하고 관리합니다.</span>
                    </div>
                    <span class="arrow">＞</span>
                </a>
            </section>
        <% } %>

    </div>
</div>

<div id="deleteModal">
    <div class="modal-content">
        <h3 style="margin-top:0; color:var(--danger);">계정 탈퇴 확인</h3>
        <p style="font-size:14px; color:var(--text-sub); line-height:1.5;">
            본인 확인을 위해 비밀번호를 입력해주세요.<br>탈퇴 시 모든 데이터는 삭제됩니다.
        </p>
        <form action="<%= cp %>/mypage/deleteAccountAction.jsp" method="post">
            <input type="password" name="current_pwd" class="input-box" placeholder="비밀번호 입력" required>
            <div class="modal-btn-group">
                <button type="button" class="modal-btn" style="background:#f1f5f9;" onclick="closeDeleteModal()">취소</button>
                <button type="submit" class="modal-btn" style="background:var(--danger); color:#fff;">탈퇴 확정</button>
            </div>
        </form>
    </div>
</div>

<script>
    function confirmDelete() {
        document.getElementById('deleteModal').style.display = 'flex';
    }
    function closeDeleteModal() {
        document.getElementById('deleteModal').style.display = 'none';
    }
    window.onclick = function(event) {
        if (event.target === document.getElementById('deleteModal')) {
            closeDeleteModal();
        }
    }
</script>

</body>
</html>

